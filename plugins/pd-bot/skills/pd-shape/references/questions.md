# Question format

The owner reads each question in a small terminal tab.

- One decision per question, about 25 words. `header` is the ticket number (or slug) plus a word, for
  example `#397 scope`. Do not ask how to implement or test: that is the worker's call.
- 2 to 4 options, your recommendation first, labeled `(Recommended)` and worded so "yes" accepts it; at
  most 4 questions per call, the most blocking first.
- Without `AskUserQuestion`, write numbered text: one block per decision, one option per line.

`AskUserQuestion` shows `question` as one paragraph, cannot render a table, and hides text printed just
before it. So evidence goes in the `preview` of the option that accepts it, a boxed block: one item per
line, at most 55 characters (it wraps there), with the exact names, numbers and paths the owner must
check. `preview` works only on a single-select question. A "confirm all" question names the count, for
example "Accept the 5 recommended answers?", has every item in the preview, and offers "I will adjust".
