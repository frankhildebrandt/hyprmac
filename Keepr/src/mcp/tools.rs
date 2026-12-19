use std::path::{Path, PathBuf};

use anyhow::Result;
use serde::de::DeserializeOwned;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};

use super::Failure;
use crate::control::Control;

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Scan {
    #[serde(default)]
    roots: Vec<PathBuf>,
    #[serde(default)]
    storage: bool,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Check {
    path: PathBuf,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Remove {
    path: PathBuf,
    confirmation: String,
}

pub fn list() -> Value {
    let path = json!({"type": "string", "description": "Absolute path of the worktree"});
    json!([
        {
            "name": "scan",
            "description": "Read local Git repositories with changes, unpushed commits, stashes, worktrees and merged pull requests. Changes nothing.",
            "inputSchema": schema(&json!({
                "roots": {
                    "type": "array",
                    "items": {"type": "string"},
                    "description": "Absolute paths to search instead of the configured roots",
                },
                "storage": {
                    "type": "boolean",
                    "description": "Also measure temporary files, debug builds and app data, which takes longer. Default: false",
                },
            }), &[]),
            "annotations": {"readOnlyHint": true},
        },
        {
            "name": "worktree_check",
            "description": "Check whether a merged worktree can be removed. Returns the plan, including ignored files that would be deleted, and its confirmation. Changes nothing.",
            "inputSchema": schema(&json!({"path": path}), &["path"]),
            "annotations": {"readOnlyHint": true},
        },
        {
            "name": "worktree_remove",
            "description": "Permanently delete a merged worktree with its ignored files and its local branch. Show the user the complete plan from worktree_check first and call this only after their explicit consent.",
            "inputSchema": schema(&json!({
                "path": path,
                "confirmation": {
                    "type": "string",
                    "description": "The confirmation from the plan the user has approved",
                },
            }), &["path", "confirmation"]),
            "annotations": {"readOnlyHint": false, "destructiveHint": true},
        },
    ])
}

fn schema(properties: &Value, required: &[&str]) -> Value {
    json!({
        "type": "object",
        "properties": properties,
        "required": required,
        "additionalProperties": false,
    })
}

pub fn call(params: &Value, control: &Control) -> Result<Value, Failure> {
    let arguments = params.get("arguments").cloned().unwrap_or(json!({}));
    match params["name"].as_str().unwrap_or_default() {
        "scan" => {
            let Scan { roots, storage } = parse(arguments)?;
            roots.iter().try_for_each(|root| absolute(root))?;
            Ok(result(control.scan(&roots, storage)))
        }
        "worktree_check" => {
            let Check { path } = parse(arguments)?;
            absolute(&path)?;
            Ok(result(control.check(&path)))
        }
        "worktree_remove" => {
            let Remove { path, confirmation } = parse(arguments)?;
            absolute(&path)?;
            Ok(result(control.remove(&path, &confirmation)))
        }
        name => Err(invalid(format!("Unknown tool: {name}"))),
    }
}

fn parse<T: DeserializeOwned>(arguments: Value) -> Result<T, Failure> {
    serde_json::from_value(arguments).map_err(|error| invalid(error.to_string()))
}

/// The client does not know the working folder of the server.
fn absolute(path: &Path) -> Result<(), Failure> {
    if path.is_absolute() {
        Ok(())
    } else {
        Err(invalid(format!("Not an absolute path: {}", path.display())))
    }
}

fn invalid(message: String) -> Failure {
    Failure(-32602, message)
}

/// Failed commands are ordinary tool results, so that the model can read the reason.
fn result(outcome: Result<impl Serialize>) -> Value {
    let text = outcome.and_then(|value| Ok(serde_json::to_string(&value)?));
    json!({
        "isError": text.is_err(),
        "content": [{"type": "text", "text": text.unwrap_or_else(|error| format!("{error:#}"))}],
    })
}
