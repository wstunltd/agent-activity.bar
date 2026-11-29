// Drives the Omarchy bar activity icon: agent run starts -> icon on, settled -> off.
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export default function (pi: ExtensionAPI) {
  const run = (arg: "start" | "stop") =>
    pi.exec("agent-activity", [arg, "pi"], { timeout: 5000 }).catch(() => {});

  pi.on("agent_start", async () => { await run("start"); });
  pi.on("turn_end", async () => { await run("start"); });          // keep the flag fresh
  pi.on("tool_execution_end", async () => { await run("start"); });
  pi.on("agent_settled", async () => { await run("stop"); });      // true idle (agent_end may auto-retry)
  pi.on("session_shutdown", async () => { await run("stop"); });
}
