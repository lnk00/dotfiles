// Does what the page script (scripts/keys.js) asks for:
//
// - run: an Ardia command. Ardia (0.2.52) doesn't let a plugin call `run`, so each
//   command goes through the ardia command instead: `ardia-cli call run -p
//   command=<name>`, as the menus and the command bar run it. The first time,
//   Ardia asks in its window whether the ardia command may control it; that
//   answer is kept. Only the commands below: a page can't make the plugin run
//   anything else.
// - open: a link (F) in a new background tab, right after the current one;
//   http and https only.
//
// Every request gets an answer, { ok } or { error }; the page script shows errors.
import { message, reply } from "ardia/extensions";
import { spawn, output, exit } from "ardia/process";
import { active, open } from "ardia/tabs";

const COMMANDS = new Set([
  "focusCommandBar",
  "newTab",
  "searchTabs",
  "nextTab",
  "previousTab",
  "back",
  "forward",
  "closeTab",
  "reopenClosedTab",
  "reload",
  "copyUrl",
]);

function answer(event, payload) {
  if (event.requestId === null || event.requestId === undefined) return;
  try {
    reply(event.client, event.requestId, payload);
  } catch (error) {
    console.error(`modal: reply failed: ${error}`);
  }
}

// running ardia-cli processes: id → { event, command, stderr }
const running = new Map();
// exits that arrived before spawn() gave us the id
const early = new Map();

function finish(id, code) {
  const job = running.get(id);
  if (!job) {
    early.set(id, code);
    return;
  }
  running.delete(id);
  if (code === 0) {
    answer(job.event, { ok: true });
    return;
  }
  const why = job.stderr.trim().split("\n")[0] || `ardia-cli exited with ${code}`;
  console.error(`modal: ${job.command} failed: ${why}`);
  answer(job.event, { error: why });
}

output.on(({ id, stream, data }) => {
  const job = running.get(id);
  if (job && stream === "stderr" && job.stderr.length < 2000) job.stderr += data;
});

exit.on(({ id, code }) => finish(id, code));

function openTab(event) {
  const url = String(event.payload?.url ?? "");
  if (!/^https?:\/\//i.test(url)) {
    answer(event, { error: "only http and https links open in a new tab" });
    return;
  }
  const tab = active();
  open(url, tab ? { background: true, after: tab.id } : { background: true }).then(
    () => answer(event, { ok: true }),
    (error) => {
      console.error(`modal: open failed: ${error}`);
      answer(event, { error: String(error) });
    },
  );
}

message.on((event) => {
  if (event.topic === "open") {
    openTab(event);
    return;
  }
  if (event.topic !== "run") return;
  const command = event.payload?.command;
  if (!COMMANDS.has(command)) {
    answer(event, { error: `${command} isn't a command this plugin runs` });
    return;
  }
  spawn("ardia-cli", ["call", "run", "-p", `command=${command}`], {}).then(
    ({ id }) => {
      running.set(id, { event, command, stderr: "" });
      if (early.has(id)) {
        const code = early.get(id);
        early.delete(id);
        finish(id, code);
      }
    },
    (error) => {
      console.error(`modal: couldn't start ardia-cli: ${error}`);
      answer(event, { error: `couldn't start ardia-cli: ${error}` });
    },
  );
});
