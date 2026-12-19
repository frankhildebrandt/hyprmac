use std::sync::{Mutex, PoisonError, mpsc};
use std::thread;

const WORKERS: usize = 8;

/// Handles items on several threads while `produce` is still finding more of them.
pub fn run<T: Send>(produce: impl FnOnce(&mut dyn FnMut(T)), handle: &(impl Fn(T) + Sync)) {
    let (sender, receiver) = mpsc::channel();
    let queue = Mutex::new(receiver);
    thread::scope(|scope| {
        for _ in 0..WORKERS {
            scope.spawn(|| {
                while let Some(item) = next(&queue) {
                    handle(item);
                }
            });
        }
        produce(&mut |item| {
            sender
                .send(item)
                .expect("workers run until the queue closes");
        });
        drop(sender);
    });
}

fn next<T>(queue: &Mutex<mpsc::Receiver<T>>) -> Option<T> {
    let receiver = queue.lock().unwrap_or_else(PoisonError::into_inner);
    receiver.recv().ok()
}
