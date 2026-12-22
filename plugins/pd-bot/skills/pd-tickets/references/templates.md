# Ticket templates

The body for each type. `<footer>` is the three lines in `process.md`, Ticket types.

## feature

    ## Problem
    <what the user or team cannot do today, 1-3 lines>

    ## Proposed change
    <what to build>

    ## Acceptance criteria
    - AC1: <observable result>
    - AC2: <observable result>

    ## Out of scope
    - <item>

    <footer>

## bug

AC1 is always the failing repro test: the harness requires it before a fix.

    ## Actual
    <what happens now, with the exact output or error>

    ## Expected
    <what should happen>

    ## Repro
    1. <step>
    2. <step>

    ## Acceptance criteria
    - AC1: a test reproduces the bug and fails before the fix
    - AC2: <observable result after the fix>

    ## Out of scope
    - <item>

    <footer>

## docs

`Verify:` uses a check such as `grep -c '<exact text>' <file>` prints `1`, or a link check the repo
already has exits 0.

    ## Problem
    <what is missing, wrong or out of date, with the file path>

    ## Change
    - <file>: <what to add or fix>

    ## Acceptance criteria
    - AC1: <exact heading, line or link that exists after the change>

    ## Out of scope
    - <item>

    <footer>
