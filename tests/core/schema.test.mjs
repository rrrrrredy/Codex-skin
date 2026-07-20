import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  "..",
  "..",
);

test("published JSON schemas are draft 2020-12 documents", async () => {
  for (const filename of ["session-status.schema.json", "theme.schema.json"]) {
    const schema = JSON.parse(
      await fs.readFile(path.join(ROOT, "schemas", filename), "utf8"),
    );
    assert.equal(
      schema.$schema,
      "https://json-schema.org/draft/2020-12/schema",
    );
    assert.equal(schema.type, "object");
    assert.equal(schema.additionalProperties, false);
  }
});
