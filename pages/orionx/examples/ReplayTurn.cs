#:property PublishAot=false
// Offline replay of one edit turn. No network, model or MCP process.
using System.Text.Json;
using System.Text.Json.Nodes;

const string tool = "orionx_update_items";
const string callId = "move-title";
var allowed = JsonElement.Parse("""
    { "design_handle": "demoHandleForInvoiceAA", "dry_run": false,
      "updates": [ { "item_id": "_7", "set": { "x_mm": 21 } } ] }
    """);
var input = allowed;
if (args.Length > 0)
{
    var rpc = JsonElement.Parse(File.ReadAllText(args[0]));
    var p = rpc.GetProperty("params");
    if (rpc.GetProperty("method").GetString() != "tools/call" ||
        p.GetProperty("name").GetString() != tool)
        throw new InvalidDataException("Expected an update request.");
    input = p.GetProperty("arguments");
}
// ---
static string Frame(string name, object data) =>
    $"event: {name}\ndata: {JsonSerializer.Serialize(data)}\n\n";

string turn = Guid.NewGuid().ToString();
var start = Frame("turn.started", new { turnId = turn });
var delta = Frame("text.delta", new { text = "Checking the title." });
var call = Frame("tool.call", new { toolUseId = callId, name = tool, input });
string Finish(string reason) => Frame("turn.completed", new {
    turnId = turn, stopReason = reason,
    usage = new {
        turnMicroUsd = 0, monthUsedMicroUsd = 0, monthLimitMicroUsd = 0
    }
});
var pending = start + ": hb\n\n" + delta + call;
var stream = pending + Finish("toolUse");
// ---
// The gateway sends a single JSON data line per named event.
static IEnumerable<(string Name, JsonElement Data)> Frames(string stream)
{
    using var lines = new StringReader(stream);
    string? name = null, data = null;
    while (lines.ReadLine() is string line)
    {
        if (line.StartsWith(':')) continue;
        if (line.StartsWith("event: ")) name = line[7..];
        else if (line.StartsWith("data: ")) data = line[6..];
        else if (line.Length == 0)
        {
            if (name != null && data != null)
                yield return (name, JsonElement.Parse(data));
            name = data = null;
        }
    }
}
// ---
List<JsonElement> Ready(string stream)
{
    var queue = new List<JsonElement>();
    bool started = false;
    foreach (var (name, data) in Frames(stream))
    {
        if (name == "turn.started")
        {
            if (started || data.GetProperty("turnId").GetString() != turn)
                return [];
            started = true;
        }
        else if (!started || name == "error") return [];
        else if (name == "tool.call") queue.Add(data);
        else if (name == "turn.completed")
        {
            if (data.GetProperty("turnId").GetString() != turn ||
                data.GetProperty("stopReason").GetString() != "toolUse")
                return [];
            return queue;
        }
    }
    return [];  // Incomplete stream. A real client checks the server.
}
// ---
int writes = 0;
JsonElement Continue(JsonElement proposal, bool approved)
{
    var id = proposal.GetProperty("toolUseId").GetString();
    var patch = proposal.GetProperty("input");
    bool run = approved && proposal.GetProperty("name").GetString() == tool
                        && JsonElement.DeepEquals(patch, allowed);
    if (run) writes++;  // Stand-in for a single local call.
    string text = run ? "Example edit applied." : "Example edit declined.";
    var result = new {
        toolUseId = id, isError = !run,
        content = new[] { new { type = "text", text } }
    };
    return JsonSerializer.SerializeToElement(new {
        clientTurnId = Guid.NewGuid(), toolResults = new[] { result }
    });
}
// ---
static void Check(bool ok)
{
    if (!ok) throw new InvalidDataException("Replay failed.");
}

Check(Ready(pending).Count == 0);
Check(Ready(stream.TrimEnd()).Count == 0);
Check(Ready(pending + Finish("endTurn")).Count == 0);
Check(Ready(pending + Frame("error", new { code = "demo" })).Count == 0);
Console.WriteLine("incomplete, endTurn or error -> 0 edits");

var proposal = Ready(stream).Single();
var denied = Continue(proposal, false);
var error = denied.GetProperty("toolResults")[0].GetProperty("isError");
Check(error.GetBoolean());
var changed = JsonNode.Parse(proposal.GetRawText())!;
changed["input"]!["updates"]![0]!["set"]!["x_mm"] = 24;
var refused = Continue(JsonSerializer.SerializeToElement(changed), true);
Check(refused.GetProperty("toolResults")[0]
             .GetProperty("isError").GetBoolean());
Check(writes == 0);
Console.WriteLine("declined -> 0 edits");

var next = Continue(proposal, true);
var reply = next.GetProperty("toolResults")[0];
Check(reply.GetProperty("toolUseId").GetString() == callId);
Check(next.GetProperty("clientTurnId").GetString() != turn);
Check(writes == 1 && !reply.GetProperty("isError").GetBoolean());
Console.WriteLine($"approved -> {writes} edit, result for {callId}");
if (args is [_, "--trace"])
{
    Console.Write(stream);
    Console.WriteLine(next.GetRawText());
}
