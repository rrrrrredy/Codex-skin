import { readdir } from "node:fs/promises";
import { spawn } from "node:child_process";
import path from "node:path";
import process from "node:process";

async function collect(directory) {
  const entries = await readdir(directory, { withFileTypes: true });
  const files = [];
  for (const entry of entries) {
    const absolute = path.join(directory, entry.name);
    if (entry.isDirectory()) files.push(...(await collect(absolute)));
    else if (entry.isFile() && entry.name.endsWith(".test.mjs"))
      files.push(absolute);
  }
  return files;
}

const directories = process.argv.slice(2);
if (directories.length === 0)
  throw new Error("Pass at least one test directory.");

const files = (await Promise.all(directories.map(collect))).flat().sort();
if (files.length === 0)
  throw new Error(`No .test.mjs files found in: ${directories.join(", ")}`);

const child = spawn(process.execPath, ["--test", ...files], {
  stdio: "inherit",
});
child.on("exit", (code, signal) => {
  if (signal) process.kill(process.pid, signal);
  else process.exitCode = code ?? 1;
});
