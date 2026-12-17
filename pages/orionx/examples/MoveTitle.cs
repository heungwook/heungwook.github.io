#:property PublishAot=false
// Offline example. Every item, handle and reply is synthetic.
using System.Text.Json;

const string handle = "demoHandleForInvoiceAA";
const string itemId = "_7";

static decimal ReadTitle(JsonElement detail)
{
    var row = detail.GetProperty("row");
    if (detail.GetProperty("item_id").GetString() != itemId ||
        row.GetProperty("item_id").GetString() != itemId ||
        row.GetProperty("type").GetString() != "text" ||
        row.GetProperty("design_page_index").GetInt32() != 0 ||
        (row.TryGetProperty("parent_group_id", out var group) &&
         group.ValueKind != JsonValueKind.Null))
        throw new InvalidDataException("Expected the page-level title.");
    return row.GetProperty("x_mm").GetDecimal();
}

var before = JsonElement.Parse("""
    { "item_id": "_7", "row": {
        "item_id": "_7", "type": "text", "design_page_index": 0,
        "x_mm": 18, "y_mm": 12, "w_mm": 42, "h_mm": 8
    } }
    """);
decimal target = ReadTitle(before) + 3m;
// ---
static JsonElement Move(decimal x, bool dryRun, int requestId)
{
    if (x is < 0 or > 5000) throw new ArgumentOutOfRangeException(nameof(x));
    var patch = new { item_id = itemId, set = new { x_mm = x } };
    var args = new {
        design_handle = handle, dry_run = dryRun, updates = new[] { patch }
    };
    return JsonSerializer.SerializeToElement(new {
        jsonrpc = "2.0", id = requestId, method = "tools/call",
        @params = new { name = "orionx_update_items", arguments = args }
    });
}

var check = Move(target, true, 11);
var edit = Move(target, false, 12);
if (args is ["--emit"])
{
    Console.WriteLine(edit.GetRawText());
    return;
}
// ---
// Read the structured content of a successful, single-item tool call.
static string Inspect(JsonElement body, bool expectedDryRun)
{
    var result = body.GetProperty("results").EnumerateArray().Single();
    if (body.GetProperty("dry_run").GetBoolean() != expectedDryRun ||
        result.GetProperty("index").GetInt32() != 0)
        throw new InvalidDataException("Unexpected response.");

    var status = result.GetProperty("status").GetString();
    if (status == "rejected") return "rejected";
    if (result.GetProperty("item_id").GetString() != itemId ||
        status is not ("applied" or "mismatch"))
        throw new InvalidDataException("Unexpected item or status.");

    string? checkpoint = body.TryGetProperty("checkpoint_id", out var id)
        ? id.GetString() : null;
    if (expectedDryRun != string.IsNullOrEmpty(checkpoint))
        throw new InvalidDataException("Unexpected checkpoint state.");
    if (status == "mismatch") return "review values";
    return expectedDryRun ? "would apply" : $"applied at {checkpoint}";
}
// ---
static void Expect(bool condition)
{
    if (!condition) throw new InvalidDataException("Test failed.");
}

var trial = JsonElement.Parse("""
    { "dry_run": true, "state": { "dirty": false },
      "results": [ { "index": 0, "item_id": "_7", "status": "applied" } ] }
    """);
var committed = JsonElement.Parse("""
    { "dry_run": false, "checkpoint_id": "c1", "state": { "dirty": true },
      "results": [ { "index": 0, "item_id": "_7", "status": "applied" } ] }
    """);
var after = JsonElement.Parse("""
    { "item_id": "_7", "row": {
        "item_id": "_7", "type": "text", "design_page_index": 0,
        "x_mm": 21, "y_mm": 12, "w_mm": 42, "h_mm": 8
    } }
    """);

static JsonElement Arguments(JsonElement request) =>
    request.GetProperty("params").GetProperty("arguments");
Expect(Arguments(check).GetProperty("dry_run").GetBoolean());
Expect(!Arguments(edit).GetProperty("dry_run").GetBoolean());
Expect(JsonElement.DeepEquals(Arguments(check).GetProperty("updates"),
                              Arguments(edit).GetProperty("updates")));
Expect(Inspect(trial, true) == "would apply");
Expect(Inspect(committed, false) == "applied at c1");
Expect(ReadTitle(after) == target && target == 21m);
Console.WriteLine(Inspect(trial, true));
Console.WriteLine(Inspect(committed, false));
Console.WriteLine($"read back {ReadTitle(after)} mm");
// ---
var different = JsonElement.Parse("""
    { "dry_run": false, "checkpoint_id": "c1", "state": { "dirty": true },
      "results": [ { "index": 0, "item_id": "_7", "status": "mismatch",
        "mismatches": [ { "property": "x_mm",
                          "requested": "21", "actual": "20.9" } ] } ] }
    """);
var rejected = JsonElement.Parse("""
    { "dry_run": false, "state": { "dirty": false },
      "results": [ { "index": 0, "item_id": "_7", "status": "rejected" } ] }
    """);
Expect(Inspect(different, false) == "review values");
Expect(Inspect(rejected, false) == "rejected");
Console.WriteLine("mismatch and rejection checked");
