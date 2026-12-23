# Project Agents.md Guide

This is a [MoonBit](https://docs.moonbitlang.com) project.

## Project Structure

- MoonBit packages are organized per directory; each directory contains a `moon.pkg` file listing its dependencies.
- In the toplevel directory, there is a `moon.mod` file listing module metadata.

## Coding convention

- MoonBit code is organized in block style, each block is separated by `///|`.
- Try to keep deprecated blocks in file called `deprecated.mbt` in each directory.

## Tooling

- `moon fmt` formats code. `moon info` updates the generated `.mbti` interface. Run `moon info && moon fmt` in the last step.
- Run `moon test` to check tests pass. Prefer `assert_eq` or `assert_true(pattern is Pattern(...))` for stable results.
