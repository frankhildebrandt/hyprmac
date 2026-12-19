use anyhow::{Result, bail};

/// The order of the repository list.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Sort {
    /// Repositories with unfinished work first.
    #[default]
    Work,
    Name,
    Changes,
    Commits,
    Stashes,
}

impl Sort {
    pub fn next(self) -> Self {
        match self {
            Self::Work => Self::Name,
            Self::Name => Self::Changes,
            Self::Changes => Self::Commits,
            Self::Commits => Self::Stashes,
            Self::Stashes => Self::Work,
        }
    }
}

/// An action that `bind` can assign to a key.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Command {
    Next,
    Previous,
    First,
    Last,
    PageDown,
    PageUp,
    NextPanel,
    PreviousPanel,
    ShowRepos,
    ShowStorage,
    Filter,
    /// Without a value, each call selects the next order.
    Sort(Option<Sort>),
    Refresh,
    ReloadConfig,
    RemoveWorktree,
    Help,
    Cancel,
    Quit,
}

impl Command {
    pub const ALL: [Self; 18] = [
        Self::Next,
        Self::Previous,
        Self::First,
        Self::Last,
        Self::PageDown,
        Self::PageUp,
        Self::NextPanel,
        Self::PreviousPanel,
        Self::ShowRepos,
        Self::ShowStorage,
        Self::Filter,
        Self::Sort(None),
        Self::Refresh,
        Self::ReloadConfig,
        Self::RemoveWorktree,
        Self::Help,
        Self::Cancel,
        Self::Quit,
    ];

    pub fn parse(fields: &[String]) -> Result<Self> {
        let fields: Vec<&str> = fields.iter().map(String::as_str).collect();
        Ok(match fields[..] {
            ["list.next"] => Self::Next,
            ["list.previous"] => Self::Previous,
            ["list.first"] => Self::First,
            ["list.last"] => Self::Last,
            ["list.page_down"] => Self::PageDown,
            ["list.page_up"] => Self::PageUp,
            ["panel.next"] => Self::NextPanel,
            ["panel.previous"] => Self::PreviousPanel,
            ["view.repositories"] => Self::ShowRepos,
            ["view.storage"] => Self::ShowStorage,
            ["list.filter"] => Self::Filter,
            ["list.sort"] => Self::Sort(None),
            ["list.sort", "work"] => Self::Sort(Some(Sort::Work)),
            ["list.sort", "name"] => Self::Sort(Some(Sort::Name)),
            ["list.sort", "changes"] => Self::Sort(Some(Sort::Changes)),
            ["list.sort", "commits"] => Self::Sort(Some(Sort::Commits)),
            ["list.sort", "stashes"] => Self::Sort(Some(Sort::Stashes)),
            ["scan.refresh"] => Self::Refresh,
            ["config.reload"] => Self::ReloadConfig,
            ["worktree.remove"] => Self::RemoveWorktree,
            ["app.help"] => Self::Help,
            ["app.cancel"] => Self::Cancel,
            ["app.quit"] => Self::Quit,
            _ => bail!("Unknown command or invalid arguments: {}", fields.join(" ")),
        })
    }
}
