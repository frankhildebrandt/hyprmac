use std::path::PathBuf;
use std::sync::mpsc::Sender;
use std::thread;

use super::app::{Folders, Message};
use crate::discovery::Search;
use crate::github::GitHub;
use crate::removal::{self, Plan};
use crate::scan::{scan_all, scan_repo};

/// Runs slow work on background threads. Results no longer matter once the interface has closed.
pub struct Worker {
    sender: Sender<Message>,
    github: GitHub,
}

impl Worker {
    pub fn new(sender: Sender<Message>, github: GitHub) -> Self {
        Self { sender, github }
    }

    pub fn scan(&self, folders: Folders) {
        self.spawn(move |sender, github| {
            let result = Search::new(&folders.roots, &folders.exclude)
                .map(|search| {
                    scan_all(&search, github, &|event| send(sender, Message::Scan(event)));
                })
                .map_err(|error| format!("{error:#}"));
            send(sender, Message::ScanFinished(result));
        });
    }

    pub fn prepare(&self, repo: PathBuf, path: PathBuf) {
        self.spawn(move |sender, github| {
            let plan = removal::prepare(&repo, &path, github);
            send(sender, Message::Planned(plan));
        });
    }

    /// Reads the repository again afterwards, whether or not the removal succeeded.
    pub fn remove(&self, plan: Plan) {
        self.spawn(move |sender, github| {
            let outcome = removal::execute(&plan, github);
            send(sender, Message::Removed(outcome));
            let report = scan_repo(&plan.repo, github);
            send(sender, Message::Rescanned(report));
        });
    }

    fn spawn(&self, work: impl FnOnce(&Sender<Message>, &GitHub) + Send + 'static) {
        let (sender, github) = (self.sender.clone(), self.github.clone());
        thread::spawn(move || work(&sender, &github));
    }
}

fn send(sender: &Sender<Message>, message: Message) {
    let _ = sender.send(message);
}
