import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";

// Keep the predicate from ubiquity/action-conventional-commits at
// b35d0804a7c274a295a55ae4c388429d1f1a7fce.
const allowedTypes = new Set([
  "feat", "fix", "docs", "style", "refactor", "test", "build", "perf", "ci",
  "chore", "revert", "merge", "update", "wip",
]);

function isValidCommitMessage(message) {
  if (["Merge ", "Revert ", "Update ", "Initial commit"].some((prefix) => message.startsWith(prefix))) {
    return true;
  }

  const [prefix] = message.split(":");
  const type = prefix.toLowerCase().replace(/\(\S*?\)/, "").replace(/[^a-z]/g, "");
  return allowedTypes.has(type);
}

const event = JSON.parse(readFileSync(process.env.GITHUB_EVENT_PATH, "utf8"));
const message = process.env.GITHUB_EVENT_NAME === "pull_request"
  ? execFileSync("git", ["show", "-s", "--format=%B", "HEAD"], { encoding: "utf8" })
  : event.commits?.at(-1)?.message;

if (message === undefined) {
  console.log("No commits to check.");
} else if (isValidCommitMessage(message)) {
  console.log("The latest commit follows the Conventional Commits specification.");
} else {
  console.error("The latest commit does not follow the Conventional Commits specification.");
  process.exitCode = 1;
}
