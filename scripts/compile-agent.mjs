import { compileSource, parse } from "@sf-agentscript/agentforce";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const agentPath = path.join(
  root,
  "force-app/main/default/aiAuthoringBundles/Quote_Desk_Agent/Quote_Desk_Agent.agent"
);
const source = fs.readFileSync(agentPath, "utf8");
const doc = parse(source);
const compiled = compileSource(source);
const diagnostics = [...(doc.diagnostics || []), ...(compiled.diagnostics || [])];
const errors = diagnostics.filter((d) => d.severity === 1 || d.severity === "Error");

if (doc.hasErrors || errors.length) {
  console.error(JSON.stringify({ ok: false, diagnostics }, null, 2));
  process.exit(1);
}

console.log(
  JSON.stringify(
    {
      ok: true,
      compiler: "@sf-agentscript/agentforce",
      file: path.relative(root, agentPath),
      diagnostics: diagnostics.length,
    },
    null,
    2
  )
);
