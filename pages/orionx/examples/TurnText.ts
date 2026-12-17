// One displayed answer, starting from the first delta of a single turn.
type Change =
  | { kind: "append"; text: string }
  | { kind: "reset" };

function reconcile(shown: string, final: string): Change[] {
  if (shown === final) return [];
  if (final.startsWith(shown)) {
    return [{ kind: "append", text: final.slice(shown.length) }];
  }
  const changes: Change[] = [{ kind: "reset" }];
  if (final.length > 0) changes.push({ kind: "append", text: final });
  return changes;
}

function display(shown: string, changes: Change[]): string {
  return changes.reduce((s, c) => c.kind === "reset" ? "" : s + c.text, shown);
}
// ---
const cases: [string, string, string][] = [
  ["Title", "Title at 21 mm", "append"],
  ["Moving", "Edit declined", "reset,append"],
  ["Done", "Done", ""],
  ["Partial", "", "reset"]
];
for (const [shown, final, expected] of cases) {
  const changes = reconcile(shown, final);
  const kinds = changes.map(c => c.kind).join(",");
  if (kinds !== expected || display(shown, changes) !== final) {
    throw new Error("Recovery failed");
  }
  console.log(kinds || "no change");
}
