# CLAUDE.md

## Project Overview

This is a 3D arcade platform game inspired by Super Monkey Ball.
The project is developed using Godot 4 and GDScript.

## General Development Rules

- Use GDScript.
- Prefer Godot's built-in nodes and physics systems.
- Keep scripts modular and responsibilities separated.
- Avoid unnecessary abstractions and overengineering.
- Use typed GDScript wherever practical.
- Use descriptive variable and function names.
- Expose gameplay tuning parameters using @export.
- Avoid modifying unrelated files when implementing features.

## Architecture

- Keep player movement separate from camera behavior.
- Keep gameplay systems independent where practical.
- Prefer reusable scenes for gameplay objects.
- Keep level-specific logic separate from global game logic.

## AI Development Guidelines

- For any game-development task, load the `router` skill first and follow the skill it points to.
- Inspect existing code before modifying it.
- For substantial features, propose a plan before implementation.
- Implement one feature at a time.
- Do not rewrite working systems unnecessarily.
- Explain significant architectural decisions.
- Run available checks after making changes.
- Never claim something was tested in-game unless it actually was.

## Testing

- Test gameplay changes inside the Godot editor.
- Check for script errors and runtime errors.
- Preserve existing functionality when modifying systems.
