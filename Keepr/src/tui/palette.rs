use std::env;

use ratatui::style::{Color, Style};

use crate::config::{ColorMode, Colors, Rgb};

/// The color range that the terminal supports.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Depth {
    TrueColor,
    Indexed,
    Ansi,
    Plain,
}

/// The variables that describe color support.
#[derive(Clone, Debug, Default)]
pub struct Environment {
    pub no_color: String,
    pub color_term: String,
    pub term: String,
}

impl Environment {
    pub fn current() -> Self {
        let read = |name| env::var(name).unwrap_or_default();
        Self {
            no_color: read("NO_COLOR"),
            color_term: read("COLORTERM"),
            term: read("TERM"),
        }
    }
}

impl Depth {
    /// An explicit choice in the configuration overrides the environment.
    pub fn detect(mode: ColorMode, environment: &Environment) -> Self {
        match mode {
            ColorMode::TrueColor => Self::TrueColor,
            ColorMode::Indexed => Self::Indexed,
            ColorMode::Ansi => Self::Ansi,
            ColorMode::Plain => Self::Plain,
            ColorMode::Auto if !environment.no_color.is_empty() => Self::Plain,
            ColorMode::Auto => match environment.color_term.as_str() {
                "truecolor" | "24bit" => Self::TrueColor,
                _ if environment.term.contains("256color") => Self::Indexed,
                _ => Self::Ansi,
            },
        }
    }
}

#[derive(Clone, Copy, Debug)]
pub struct Palette {
    depth: Depth,
    colors: Colors,
}

impl Palette {
    pub fn new(depth: Depth, colors: Colors) -> Self {
        Self { depth, colors }
    }

    pub fn accent(&self) -> Style {
        self.style(self.colors.accent)
    }

    pub fn good(&self) -> Style {
        self.style(self.colors.good)
    }

    pub fn warning(&self) -> Style {
        self.style(self.colors.warning)
    }

    pub fn alert(&self) -> Style {
        self.style(self.colors.alert)
    }

    /// The color at a position from 0 to 1 between good, warning and alert.
    pub fn load(&self, position: f32) -> Style {
        let Colors {
            good,
            warning,
            alert,
            ..
        } = self.colors;
        self.style(if position < 0.5 {
            mix(good, warning, position * 2.0)
        } else {
            mix(warning, alert, position * 2.0 - 1.0)
        })
    }

    /// The color at a position from 0 to 1 between accent and good.
    pub fn progress(&self, position: f32) -> Style {
        self.style(mix(self.colors.accent, self.colors.good, position))
    }

    fn style(&self, color: Rgb) -> Style {
        match self.depth {
            Depth::TrueColor => Style::new().fg(Color::Rgb(color.0, color.1, color.2)),
            Depth::Indexed => Style::new().fg(Color::Indexed(indexed(color))),
            Depth::Ansi => Style::new().fg(ansi(color)),
            Depth::Plain => Style::new(),
        }
    }
}

fn mix(from: Rgb, to: Rgb, position: f32) -> Rgb {
    let channel = |from: u8, to: u8| {
        let value = f32::from(from) + (f32::from(to) - f32::from(from)) * position.clamp(0.0, 1.0);
        value.round() as u8
    };
    Rgb(
        channel(from.0, to.0),
        channel(from.1, to.1),
        channel(from.2, to.2),
    )
}

/// The nearest entry in the color cube of 256-color terminals.
fn indexed(color: Rgb) -> u8 {
    let level = |channel: u8| match channel {
        0..48 => 0,
        48..115 => 1,
        _ => (channel - 35) / 40,
    };
    16 + 36 * level(color.0) + 6 * level(color.1) + level(color.2)
}

/// The basic color with the same strong channels.
fn ansi(color: Rgb) -> Color {
    let Rgb(red, green, blue) = color;
    let (low, high) = (red.min(green).min(blue), red.max(green).max(blue));
    let middle = low.midpoint(high);
    match (red > middle, green > middle, blue > middle) {
        (true, false, false) => Color::Red,
        (false, true, false) => Color::Green,
        (false, false, true) => Color::Blue,
        (true, true, false) => Color::Yellow,
        (true, false, true) => Color::Magenta,
        (false, true, true) => Color::Cyan,
        _ => Color::Reset,
    }
}
