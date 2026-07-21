import test from "node:test";
import assert from "node:assert/strict";
import {
  createTrustedDocumentPolicy,
  hasTrustedCodexTitle,
  matchesTrustedDocumentUrl,
} from "../../core/document-policy.mjs";

test("document policy binds app documents to the packaged app root", () => {
  const policy = createTrustedDocumentPolicy("app:///tasks/1");
  assert.deepEqual(policy, { protocol: "app:", hostname: "" });
  assert.equal(matchesTrustedDocumentUrl("app:///settings", policy), true);
  assert.equal(
    matchesTrustedDocumentUrl("app://codex/settings", policy),
    false,
  );
  assert.equal(
    matchesTrustedDocumentUrl("https://codex.example/", policy),
    false,
  );
  assert.equal(createTrustedDocumentPolicy("app://fs/media.png"), null);
  for (const value of [
    "app:/tasks",
    "app:tasks",
    "app:////fs/media",
    "app:////https://evil.example/",
  ]) {
    assert.equal(createTrustedDocumentPolicy(value), null, value);
    assert.equal(matchesTrustedDocumentUrl(value, policy), false, value);
  }
});

test("document policy binds file documents to the verified package entry", () => {
  const trustedFileRoot = "file:///C:/Program%20Files/OpenAI/app.asar";
  const policy = createTrustedDocumentPolicy(
    "file:///C:/Program%20Files/OpenAI/app.asar/index.html#tasks",
    { trustedFileRoot },
  );
  assert.ok(policy);
  assert.equal(
    matchesTrustedDocumentUrl(
      "file:///C:/Program%20Files/OpenAI/app.asar/index.html#settings",
      policy,
    ),
    true,
  );
  assert.equal(
    matchesTrustedDocumentUrl(
      "file:///C:/Program%20Files/OpenAI/app.asar/other.html",
      policy,
    ),
    false,
  );
});

test("document policy rejects remote, ambiguous, and substring-spoofed URLs", () => {
  for (const value of [
    "https://example.com/codex",
    "app://example/codex",
    "file:///tmp/codex/index.html",
    "file:///tmp/chatgpt/index.html",
    "file:///tmp/notcodex/index.html",
    "file://server/codex/index.html",
  ]) {
    assert.equal(createTrustedDocumentPolicy(value), null, value);
  }
  assert.equal(
    createTrustedDocumentPolicy("file:///tmp/app.asar/index.html", {
      trustedFileRoot:
        "file:///Applications/Codex.app/Contents/Resources/app.asar",
    }),
    null,
  );
});

test("document policy rejects encoded traversal and control characters", () => {
  const trustedFileRoot =
    "file:///Applications/Codex.app/Contents/Resources/app.asar";
  const safePolicy = createTrustedDocumentPolicy(
    `${trustedFileRoot}/index.html`,
    { trustedFileRoot },
  );
  assert.ok(safePolicy);

  for (const suffix of [
    "%2e%2e%2fevil.html",
    "%2e%2e%5cevil.html",
    "%00evil.html",
    "%1fevil.html",
    "%7fevil.html",
  ]) {
    const value = `${trustedFileRoot}/${suffix}`;
    assert.equal(
      createTrustedDocumentPolicy(value, { trustedFileRoot }),
      null,
      value,
    );
    assert.equal(matchesTrustedDocumentUrl(value, safePolicy), false, value);
  }
});

test("document title must name Codex or ChatGPT", () => {
  assert.equal(hasTrustedCodexTitle("Codex — Task"), true);
  assert.equal(hasTrustedCodexTitle("ChatGPT"), true);
  assert.equal(hasTrustedCodexTitle("Code Editor"), false);
});
