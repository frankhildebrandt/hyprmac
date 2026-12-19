mod common;

use std::io::Write;
use std::path::Path;
use std::process::Stdio;

use common::{Sandbox, program};
use serde_json::{Value, json};

/// Sends the lines to a new server and returns its answers after the input has ended.
fn talk(sandbox: &Sandbox, lines: &[String]) -> Vec<Value> {
    let mut server = program(sandbox)
        .arg("mcp")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    let mut input = server.stdin.take().unwrap();
    input
        .write_all((lines.join("\n") + "\n").as_bytes())
        .unwrap();
    drop(input);
    let output = server.wait_with_output().unwrap();
    assert!(output.status.success());
    String::from_utf8(output.stdout)
        .unwrap()
        .lines()
        .map(|line| serde_json::from_str(line).unwrap())
        .collect()
}

fn request(method: &str, params: Value) -> String {
    json!({"jsonrpc": "2.0", "id": 7, "method": method, "params": params}).to_string()
}

fn call(sandbox: &Sandbox, name: &str, arguments: Value) -> Value {
    let params = json!({"name": name, "arguments": arguments});
    talk(sandbox, &[request("tools/call", params)]).remove(0)
}

fn content(answer: &Value) -> Value {
    assert_eq!(answer["result"]["isError"], false, "{answer}");
    serde_json::from_str(answer["result"]["content"][0]["text"].as_str().unwrap()).unwrap()
}

fn path(path: &Path) -> &str {
    path.to_str().unwrap()
}

#[test]
fn introduces_itself_and_lists_its_tools() {
    let sandbox = Sandbox::new();
    let answers = talk(
        &sandbox,
        &[
            request("initialize", json!({"protocolVersion": "2025-06-18"})),
            json!({"jsonrpc": "2.0", "method": "notifications/initialized"}).to_string(),
            request("ping", json!({})),
            request("tools/list", json!({})),
        ],
    );
    assert_eq!(answers.len(), 3, "a notification has no answer");
    assert_eq!(answers[0]["id"], 7);
    assert_eq!(answers[0]["result"]["protocolVersion"], "2025-06-18");
    assert_eq!(answers[0]["result"]["serverInfo"]["name"], "HyprKeepr");
    assert_eq!(answers[1]["result"], json!({}));
    let tools = answers[2]["result"]["tools"].as_array().unwrap();
    let summary: Vec<_> = tools
        .iter()
        .map(|tool| (&tool["name"], &tool["annotations"]["readOnlyHint"]))
        .collect();
    assert_eq!(
        json!(summary),
        json!([
            ["scan", true],
            ["worktree_check", true],
            ["worktree_remove", false]
        ])
    );
}

#[test]
fn offers_its_latest_version_to_an_unknown_client() {
    let sandbox = Sandbox::new();
    let answers = talk(
        &sandbox,
        &[request(
            "initialize",
            json!({"protocolVersion": "1999-01-01"}),
        )],
    );
    assert_eq!(answers[0]["result"]["protocolVersion"], "2025-11-25");
}

#[test]
fn scans_the_given_roots_without_storage() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let root = sandbox.root();
    let report = content(&call(&sandbox, "scan", json!({"roots": [path(&root)]})));
    assert_eq!(report["repos"][0]["path"], path(&app));
    assert_eq!(report["storage"], Value::Null);
}

#[test]
fn removes_a_worktree_only_with_its_confirmation() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat", 12);
    let guessed = json!({"path": path(&done), "confirmation": "yes"});
    let refused = call(&sandbox, "worktree_remove", guessed);
    assert_eq!(refused["result"]["isError"], true);
    assert!(done.exists());

    let plan = content(&call(
        &sandbox,
        "worktree_check",
        json!({"path": path(&done)}),
    ));
    let confirmed = json!({"path": path(&done), "confirmation": plan["confirmation"]});
    let outcome = content(&call(&sandbox, "worktree_remove", confirmed));
    assert_eq!(outcome["outcome"], "removed");
    assert!(!done.exists());
}

#[test]
fn rejects_invalid_requests_and_continues() {
    let sandbox = Sandbox::new();
    let tool = |name: &str, arguments: Value| {
        request("tools/call", json!({"name": name, "arguments": arguments}))
    };
    let answers = talk(
        &sandbox,
        &[
            "{".into(),
            "[]".into(),
            request("resources/list", json!({})),
            tool("unknown", json!({})),
            tool("worktree_remove", json!({"path": "/x"})),
            tool("worktree_check", json!({"path": "/x", "force": true})),
            tool("worktree_check", json!({"path": "relative"})),
            request("ping", json!({})),
        ],
    );
    let codes: Vec<_> = answers
        .iter()
        .map(|answer| &answer["error"]["code"])
        .collect();
    assert_eq!(
        json!(codes),
        json!([-32700, -32600, -32601, -32602, -32602, -32602, -32602, null])
    );
}
