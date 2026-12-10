# Evidence in the question dialog

`AskUserQuestion` shows `question` as one paragraph, cannot render a table, and hides text printed
just before it. The option `preview` shows as a boxed block, so evidence goes there.

- Put the evidence in the `preview` of the option that accepts it, one item per line, at most 55
  characters (the box wraps there), with the exact names, numbers and paths the owner must check.
- `question` names the decision and the count, for example "Accept the 5 recommended answers?",
  in under 40 words.
- `preview` works only on a single-select question. A "confirm all" question is fine when every
  item is in the preview; offer "I will adjust" so the owner can name items to change.
