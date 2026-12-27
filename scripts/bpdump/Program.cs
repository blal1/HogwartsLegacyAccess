// Readable text of game packages: classes, default values and Blueprint code.
// bpdump PAKS REGEX OUT_DIR [--count]   One text file per package. Existing files are skipped, so a stopped run can go on.
using System.Collections.Concurrent;
using System.Text;
using System.Text.RegularExpressions;
using CUE4Parse.FileProvider;
using CUE4Parse.UE4.Versions;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;

const int MaxPackage = 8 << 20;
var provider = new DefaultFileProvider(args[0], SearchOption.TopDirectoryOnly, new VersionContainer(EGame.GAME_HogwartsLegacy), StringComparer.OrdinalIgnoreCase);
provider.ReadScriptData = true;
provider.Initialize();
await provider.MountAsync();
var rx = new Regex(args[1], RegexOptions.IgnoreCase);
var files = provider.Files.Values.Where(f => f.Extension is "uasset" or "umap" && rx.IsMatch(f.Path)).ToList();
if (args.Contains("--count"))
{
    Console.WriteLine($"{files.Count} packages, {files.Sum(f => f.Size) >> 20} MB");
    foreach (var g in files.GroupBy(f => f.Name.Split('_')[0]).OrderByDescending(g => g.Sum(f => f.Size)).Take(40))
        Console.WriteLine($"{g.Key} {g.Count()} {g.Sum(f => f.Size) >> 20} MB");
    return;
}
int ok = 0, skipped = 0, functions = 0; var failed = new ConcurrentBag<string>();
// Two readers only: the game may sit on a slow disk.
Parallel.ForEach(files, new ParallelOptions { MaxDegreeOfParallelism = 2 }, f =>
{
    var path = Path.Combine(args[2], f.PathWithoutExtension + ".txt");
    if (File.Exists(path)) { Interlocked.Increment(ref skipped); return; }
    if (f.Size > MaxPackage) { failed.Add($"{f.Path}\ttoo large ({f.Size >> 20} MB)"); return; }
    try
    {
        var exports = JArray.FromObject(provider.LoadPackage(f).GetExports(), JsonSerializer.CreateDefault());
        var text = new Printer().Package(f.Path, exports, ref functions);
        Directory.CreateDirectory(Path.GetDirectoryName(path));
        File.WriteAllText(path, text);
        var n = Interlocked.Increment(ref ok);
        if (n % 2000 == 0) Console.WriteLine($"{n} of {files.Count}");
    }
    catch (Exception e) { failed.Add($"{f.Path}\t{e.GetType().Name} {e.Message.Split('\n')[0]}"); }
});
Directory.CreateDirectory(args[2]);
File.AppendAllLines(Path.Combine(args[2], "failed.txt"), failed);
Console.WriteLine($"written {ok}, already there {skipped}, failed {failed.Count}, functions {functions}");

class Printer
{
    readonly StringBuilder o = new();

    // A field that is usually text is sometimes an object (a property called Name).
    static string S(JToken t) => t is JValue v ? v.Value?.ToString() : t is null ? null : Value(t);

    public string Package(string path, JArray exports, ref int functions)
    {
        o.Append("// ").Append(path).Append('\n');
        foreach (var e in exports.OrderBy(e => S(e["Type"]) == "Function" ? 1 : 0))
        {
            if (S(e["Type"]) == "Function") { Function(e); Interlocked.Increment(ref functions); continue; }
            o.Append("\n[").Append(e["Type"]).Append("] ").Append(e["Name"]);
            if (e["Outer"] is JToken outer && Ref(outer) is var r && r != "null") o.Append(" in ").Append(r);
            if (e["SuperStruct"] is JToken s) o.Append(" extends ").Append(Ref(s));
            o.Append('\n');
            foreach (var p in e["ChildProperties"] ?? new JArray()) o.Append("  var ").Append(Declaration(p)).Append('\n');
            foreach (var p in (e as JObject).Properties())
            {
                if (p.Name is "Type" or "Name" or "Outer" or "SuperStruct" or "ChildProperties" or "Flags" or "Class" or "Children" or "FuncMap" or "ScriptBytecode" or "Template") continue;
                if (p.Name == "Properties" && p.Value is JObject v) foreach (var q in v.Properties()) o.Append("  ").Append(q.Name).Append(" = ").Append(Value(q.Value)).Append('\n');
                else o.Append("  ").Append(p.Name).Append(" = ").Append(Value(p.Value)).Append('\n');
            }
        }
        return o.ToString();
    }

    static string Declaration(JToken p)
    {
        var type = (S(p["Type"]) ?? "?").Replace("Property", "");
        foreach (var k in new[] { "PropertyClass", "Struct", "Enum", "InterfaceClass", "SignatureFunction" }) if (p[k] is JToken c) type += "<" + Ref(c) + ">";
        foreach (var k in new[] { "Inner", "ElementProp", "KeyProp", "ValueProp" }) if (p[k] is JToken c && c.Type == JTokenType.Object) type += "<" + Declaration(c) + ">";
        var flags = S(p["PropertyFlags"]) ?? "";
        return (flags.Contains("ReturnParm") ? "return " : flags.Contains("OutParm") ? "out " : "") + type + " " + p["Name"];
    }

    void Function(JToken e)
    {
        var all = (e["ChildProperties"] ?? new JArray()).ToList();
        bool Param(JToken p) => (S(p["PropertyFlags"]) ?? "").Contains("Parm");
        var owner = e["Outer"] is JToken t ? Ref(t) + ":" : "";
        o.Append("\nfunction ").Append(owner).Append(e["Name"]).Append('(').Append(string.Join(", ", all.Where(Param).Select(Declaration))).Append(")  // ").Append(e["FunctionFlags"]).Append('\n');
        foreach (var x in e["ScriptBytecode"] ?? new JArray())
        {
            var token = S(x["Token"]);
            if (token is "EX_EndOfScript" or "EX_Nothing" or "EX_Tracepoint" or "EX_WireTracepoint") continue;
            o.Append("  ").Append((S(x["StatementIndex"]) ?? "").PadLeft(5)).Append("  ").Append(Expr(x)).Append('\n');
        }
    }

    // "Class'Package.Name'" -> Name
    static string Ref(JToken t)
    {
        if (t == null || t.Type == JTokenType.Null) return "null";
        var s = t is JObject j ? S(j["ObjectName"] ?? j["Name"] ?? j["AssetPathName"]) : t.ToString();
        if (s == null) return Value(t);
        var q = s.IndexOf('\'');
        return q >= 0 ? s[(q + 1)..].TrimEnd('\'') : s;
    }

    static string Value(JToken t)
    {
        if (t is JObject j)
        {
            if (j["ObjectName"] != null && j.Count <= 2) return Ref(j);
            if (j["AssetPathName"] != null) return S(j["AssetPathName"]);
            if (j["LocalizedString"] != null || j["SourceString"] != null) return JsonConvert.ToString(S(j["LocalizedString"] ?? j["SourceString"]));
            return "{" + string.Join(", ", j.Properties().Select(p => p.Name + ": " + Value(p.Value))) + "}";
        }
        if (t is JArray a) return "[" + string.Join(", ", a.Select(Value)) + "]";
        return t.ToString(Formatting.None);
    }

    static string Var(JToken v)
    {
        if (v is not JObject) return v?.ToString() ?? "?";
        if (v["Property"] is JObject p) return S(p["Name"]);
        if (v["Path"] is JArray path) return string.Join(".", path.Select(x => x.ToString()));
        return Ref(v);
    }

    static string Args(JToken x, string key = "Parameters") => "(" + string.Join(", ", (x[key] ?? new JArray()).Select(Expr)) + ")";

    static string Expr(JToken x)
    {
        if (x is not JObject) return x?.ToString(Formatting.None) ?? "?";
        var token = S(x["Token"]);
        if (token == null) return Value(x);
        switch (token)
        {
            case "EX_LocalVariable": case "EX_LocalOutVariable": case "EX_DefaultVariable": return Var(x["Variable"]);
            case "EX_InstanceVariable": return "self." + Var(x["Variable"]);
            case "EX_Self": return "self";
            case "EX_True": return "true";
            case "EX_False": return "false";
            case "EX_NoObject": case "EX_NoInterface": case "EX_Nothing": return "null";
            case "EX_IntZero": return "0";
            case "EX_IntOne": return "1";
            case "EX_Jump": return "goto " + x["CodeOffset"];
            case "EX_JumpIfNot": return "if not " + Expr(x["BooleanExpression"]) + " goto " + x["CodeOffset"];
            case "EX_ComputedJump": return "goto [" + Expr(x["CodeOffsetExpression"]) + "]";
            case "EX_PushExecutionFlow": return "push " + x["PushingAddress"];
            case "EX_PopExecutionFlow": return "pop";
            case "EX_PopExecutionFlowIfNot": return "if not " + Expr(x["BooleanExpression"]) + " pop";
            case "EX_Return": return "return " + Expr(x["Expression"]);
            case "EX_VirtualFunction": case "EX_LocalVirtualFunction": return x["Function"] + Args(x);
            case "EX_FinalFunction": case "EX_LocalFinalFunction": case "EX_CallMath":
                return Ref(x["Function"] ?? x["StackNode"]) + Args(x);
            case "EX_CallMulticastDelegate": return Expr(x["Delegate"]) + ".Broadcast" + Args(x);
            case "EX_Context": case "EX_Context_FailSilent": case "EX_ClassContext":
                return Expr(x["Object"] ?? x["ObjectExpression"]) + "." + Expr(x["Context"] ?? x["ContextExpression"]);
            case "EX_InterfaceContext": return Expr(x["InterfaceValue"]);
            case "EX_StructMemberContext": return Expr(x["StructExpression"]) + "." + Var(x["Property"]);
            case "EX_LetValueOnPersistentFrame": return Var(x["DestinationProperty"]) + " = " + Expr(x["AssignmentExpression"]);
            case "EX_ObjectConst": return "@" + Ref(x["Value"]);
        }
        if (token.StartsWith("EX_Let")) return Expr(x["Variable"] ?? x["VariableExpression"]) + " = " + Expr(x["Assignment"] ?? x["AssignmentExpression"] ?? x["Expression"]);
        if (token.EndsWith("Const") && x["Value"] is JToken c && x["Properties"] == null) return Value(c);
        // Anything else: its name and its parts.
        return token[3..] + "(" + string.Join(", ", (x as JObject).Properties().Where(p => p.Name is not ("Token" or "StatementIndex" or "ObjectPath")).Select(p =>
            p.Name + ": " + (p.Value is JArray a ? "[" + string.Join(", ", a.Select(Expr)) + "]" : p.Value is JObject && p.Value["Token"] != null ? Expr(p.Value) : Var(p.Value)))) + ")";
    }
}
