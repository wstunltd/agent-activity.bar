// Drives the Omarchy bar activity icon: busy -> start, idle -> stop.
import { spawn } from "node:child_process"

const run = (arg) =>
  spawn("claude-activity", [arg, "OpenCode"], { stdio: "ignore", detached: true }).unref()

export default {
  id: "bar-activity",
  setup(ctx) {
    const controller = new AbortController()

    void (async () => {
      for await (const event of ctx.event.subscribe({
        signal: controller.signal,
        types: ["session.execution.started", "session.step.started", "session.idle"],
      })) {
        if (event.type === "session.idle") run("stop")
        else run("start")
      }
    })()

    return () => controller.abort()
  },
}
