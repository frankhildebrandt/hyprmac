mod common;

use std::fs::File;
use std::io::{self, Read};
use std::os::fd::{AsFd, AsRawFd};
use std::os::unix::process::CommandExt;
use std::process::Child;
use std::time::{Duration, Instant};

use common::{Sandbox, program};
use nix::libc;
use nix::poll::{PollFd, PollFlags, poll};
use nix::pty::{Winsize, openpty};
use nix::unistd::setsid;

const BEGIN: &str = "\x1b[?2026h";
const END: &str = "\x1b[?2026l";
const CLEAR: &str = "\x1b[2J";

fn size(width: u16) -> Winsize {
    Winsize {
        ws_row: 32,
        ws_col: width,
        ws_xpixel: 0,
        ws_ypixel: 0,
    }
}

struct Screen {
    master: File,
    _process: TestProcess,
}

// Drop the master before waiting for the child. macOS may drain the PTY on exit.
struct TestProcess(Child);

impl Screen {
    fn new(sandbox: &Sandbox) -> Self {
        let pty = openpty(&size(120), None).unwrap();
        let mut command = program(sandbox);
        command
            .arg(sandbox.root())
            .env("TERM", "xterm-256color")
            .stdin(pty.slave.try_clone().unwrap())
            .stdout(pty.slave);
        // SAFETY: only session and terminal syscalls between fork and exec.
        // Crossterm opens /dev/tty for size queries. It must see only our test PTY.
        unsafe {
            command.pre_exec(|| {
                setsid()?;
                if libc::ioctl(0, libc::TIOCSCTTY as _, 0) < 0 {
                    return Err(io::Error::last_os_error());
                }
                Ok(())
            });
        }
        // The clone is close-on-exec, so the child does not inherit the master.
        let master = pty.master.try_clone().unwrap();
        drop(pty.master);
        Self {
            master: master.into(),
            _process: TestProcess(command.spawn().unwrap()),
        }
    }

    fn resize(&mut self, width: u16, target: &str) -> String {
        // SAFETY: the live PTY and the size structure outlive this ioctl.
        let result =
            unsafe { libc::ioctl(self.master.as_raw_fd(), libc::TIOCSWINSZ, &size(width)) };
        assert_eq!(result, 0);
        self.until(|s| {
            s.split_once(CLEAR)
                .is_some_and(|(_, redraw)| redraw.contains(target) && redraw.contains(END))
        })
    }

    fn readable(&self, timeout_ms: u16) -> bool {
        let mut fd = [PollFd::new(self.master.as_fd(), PollFlags::POLLIN)];
        poll(&mut fd, timeout_ms).unwrap() > 0
    }

    fn until(&mut self, ready: impl Fn(&str) -> bool) -> String {
        let deadline = Instant::now() + Duration::from_secs(5);
        let mut bytes = Vec::new();
        loop {
            let timeout = deadline
                .saturating_duration_since(Instant::now())
                .as_millis() as u16;
            assert!(timeout > 0 && self.readable(timeout), "missing redraw");
            let mut buf = [0; 8192];
            let n = self.master.read(&mut buf).unwrap();
            assert!(n > 0);
            bytes.extend_from_slice(&buf[..n]);
            let text = String::from_utf8_lossy(&bytes);
            if ready(&text) {
                return text.into_owned();
            }
        }
    }
}

impl Drop for TestProcess {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

#[test]
fn resize_presents_the_clear_and_the_new_list_together() {
    let sandbox = Sandbox::new();
    sandbox.local_repo("resize-target");
    let mut screen = Screen::new(&sandbox);
    screen.until(|s| s.contains("resize-target"));
    let output = screen.resize(84, "resize-target");
    let (before, update) = output.split_once(CLEAR).unwrap();
    assert!(
        before
            .rsplit_once(BEGIN)
            .is_some_and(|(_, tail)| !tail.contains(END)),
        "the terminal can show a blank screen before the list is ready"
    );
    let (frame, _) = update.split_once(END).unwrap();
    assert!(frame.contains("resize-target"));
}

#[test]
fn idle_polls_stop_repainting_after_a_resize() {
    let sandbox = Sandbox::new();
    sandbox.local_repo("idle-target");
    let mut screen = Screen::new(&sandbox);
    screen.until(|s| s.contains("idle-target"));
    screen.resize(100, "idle-target");

    // Let any remaining scan results settle, then require silence for several input polls.
    let deadline = Instant::now() + Duration::from_secs(2);
    while screen.readable(240) {
        assert!(
            Instant::now() < deadline,
            "the terminal keeps redrawing unchanged content"
        );
        assert!(screen.master.read(&mut [0; 8192]).unwrap() > 0);
    }
    screen.resize(120, "idle-target");
}
