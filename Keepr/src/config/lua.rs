use std::cell::RefCell;
use std::rc::Rc;

use anyhow::{Result, anyhow, ensure};
use mlua::chunk::ChunkMode;
use mlua::{Error, HookTriggers, Lua, LuaOptions, StdLib, Variadic};

const MAX_SOURCE: usize = 262_144;
const MAX_DECLARATIONS: usize = 4096;
const INSTRUCTION_BUDGET: u32 = 1_000_000;

#[derive(Debug)]
pub enum Value {
    Text(String),
    List(Vec<String>),
}

#[derive(Debug)]
pub enum Declaration {
    Option(String, Value),
    Bind(String, Vec<String>),
}

/// Collects declarations in a fresh interpreter. No HyprKeepr command runs while loading.
pub fn declarations(source: &[u8]) -> Result<Vec<Declaration>> {
    ensure!(
        source.len() <= MAX_SOURCE && source.first() != Some(&0x1b),
        "Expected Lua source up to 256 KiB"
    );
    run(source).map_err(|error| anyhow!(message(&error)))
}

fn run(source: &[u8]) -> mlua::Result<Vec<Declaration>> {
    let libraries = StdLib::TABLE | StdLib::STRING | StdLib::MATH | StdLib::JIT;
    let lua = Lua::new_with(libraries, LuaOptions::default())?;
    // Compiled code does not call the instruction hook.
    lua.load("jit.off()").exec()?;

    let records = Rc::new(RefCell::new(Vec::new()));
    let environment = lua.create_table()?;
    for name in [
        "pairs", "ipairs", "tostring", "tonumber", "math", "string", "table",
    ] {
        environment.set(name, lua.globals().get::<mlua::Value>(name)?)?;
    }
    environment.set("option", recorder(&lua, &records, option)?)?;
    environment.set("bind", recorder(&lua, &records, bind)?)?;

    lua.set_hook(
        HookTriggers::new().every_nth_instruction(INSTRUCTION_BUDGET),
        |_, _| Err(Error::runtime("Instruction budget exceeded")),
    )?;
    lua.load(source)
        .set_name("@config.lua")
        .set_mode(ChunkMode::Text)
        .set_environment(environment)
        .exec()?;
    Ok(records.take())
}

type Arguments = Variadic<mlua::Value>;

fn recorder(
    lua: &Lua,
    records: &Rc<RefCell<Vec<Declaration>>>,
    read: fn(&Arguments) -> mlua::Result<Declaration>,
) -> mlua::Result<mlua::Function> {
    let records = Rc::clone(records);
    lua.create_function(move |_, arguments: Arguments| {
        let mut records = records.borrow_mut();
        if records.len() == MAX_DECLARATIONS {
            return Err(Error::runtime("Too many declarations"));
        }
        records.push(read(&arguments)?);
        Ok(())
    })
}

fn option(arguments: &Arguments) -> mlua::Result<Declaration> {
    let [name, value] = &arguments[..] else {
        return Err(Error::runtime("Expected option and value"));
    };
    let value = match value {
        mlua::Value::Table(items) => Value::List(
            items
                .sequence_values()
                .map(|item| text(&item?))
                .collect::<mlua::Result<_>>()?,
        ),
        value => Value::Text(text(value)?),
    };
    Ok(Declaration::Option(text(name)?, value))
}

fn bind(arguments: &Arguments) -> mlua::Result<Declaration> {
    let [key, command @ ..] = &arguments[..] else {
        return Err(Error::runtime("Expected a key and a command"));
    };
    if command.is_empty() {
        return Err(Error::runtime("Expected a key and a command"));
    }
    let command = command.iter().map(text).collect::<mlua::Result<_>>()?;
    Ok(Declaration::Bind(text(key)?, command))
}

/// Accepts the scalar types that `tostring` renders predictably.
fn text(value: &mlua::Value) -> mlua::Result<String> {
    use mlua::Value::{Boolean, Integer, Number, String};
    if !matches!(value, Boolean(_) | Integer(_) | Number(_) | String(_)) {
        return Err(Error::runtime("Expected a text, number or boolean"));
    }
    let text = value.to_string()?;
    if text.contains(char::is_control) {
        return Err(Error::runtime("Invalid control character"));
    }
    Ok(text)
}

/// Drops the Lua stack trace, which is meaningless to readers of the file.
fn message(error: &Error) -> String {
    let text = match error {
        Error::CallbackError { cause, .. } => return message(cause),
        Error::SyntaxError { message, .. } | Error::RuntimeError(message) => message.clone(),
        other => other.to_string(),
    };
    text.lines().next().unwrap_or_default().to_owned()
}
