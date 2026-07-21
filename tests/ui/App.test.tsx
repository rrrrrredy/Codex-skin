import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";
import { App } from "../../src/App";

describe("Codex 2006 preview", () => {
  it("preserves the locked QQ 2006 Codex chrome copy", () => {
    render(<App />);
    expect(
      screen.getByRole("heading", { name: "Codex 2006 - 优化 KV 读写成本" }),
    ).toBeInTheDocument();
    for (const label of [
      "新建任务",
      "已安排",
      "插件",
      "站点",
      "拉取请求",
      "聊天",
    ]) {
      expect(
        screen.getAllByRole("button", { name: label }).length,
      ).toBeGreaterThan(0);
    }
    expect(screen.getByText("Codex 好友")).toBeInTheDocument();
    expect(
      screen.getByRole("button", { name: /^发送\(S\)/ }),
    ).toBeInTheDocument();
  });

  it("changes the active project without replacing the real conversation surface", async () => {
    const user = userEvent.setup();
    render(<App />);
    await user.click(screen.getByRole("button", { name: "task-board" }));
    expect(
      screen.getByRole("heading", { name: "Codex 2006 - task-board" }),
    ).toBeInTheDocument();
    expect(screen.getByTestId("conversation")).toBeInTheDocument();
    expect(screen.getByLabelText("给 Codex 发送消息")).toBeInTheDocument();
  });

  it("supports the core composer send and stop workflow", async () => {
    const user = userEvent.setup();
    render(<App />);
    const input = screen.getByLabelText("给 Codex 发送消息");
    await user.clear(input);
    await user.type(input, "检查安装脚本");
    await user.click(screen.getByRole("button", { name: /^发送\(S\)/ }));
    expect(screen.getByText("检查安装脚本")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "停止" })).toBeInTheDocument();
    await user.click(screen.getByRole("button", { name: "停止" }));
    expect(
      screen.getByRole("button", { name: /^发送\(S\)/ }),
    ).toBeInTheDocument();
  });

  it("opens the model menu and keeps the selected model visible", async () => {
    const user = userEvent.setup();
    render(<App />);
    await user.click(screen.getByRole("button", { name: "5.6 Sol 高⌄" }));
    await user.click(screen.getByRole("menuitem", { name: "5.6 Terra 中" }));
    expect(
      screen.getByRole("button", { name: "5.6 Terra 中⌄" }),
    ).toHaveAttribute("aria-expanded", "false");
  });

  it("copies a code block through the native clipboard contract", async () => {
    const user = userEvent.setup();
    render(<App />);
    const writeText = vi
      .spyOn(navigator.clipboard, "writeText")
      .mockResolvedValue(undefined);
    await user.click(screen.getAllByRole("button", { name: "复制代码" })[0]);
    expect(writeText).toHaveBeenCalledWith(
      expect.stringContaining("wrangler d1 execute"),
    );
    expect(screen.getByRole("button", { name: "已复制" })).toBeInTheDocument();
  });
});
