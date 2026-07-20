import { expect, test } from "@playwright/test";

test("desktop QQ 2006 shell keeps the complete three-column anatomy", async ({
  page,
}, testInfo) => {
  await page.goto("/");
  await expect(
    page.getByRole("heading", { name: "Codex 2006 - 优化 KV 读写成本" }),
  ).toBeVisible();
  await expect(page.getByTestId("left-rail")).toBeVisible();
  await expect(page.getByTestId("conversation")).toBeVisible();
  if (testInfo.project.name === "chromium-desktop") {
    await expect(page.getByTestId("right-rail")).toBeVisible();
    const grid = await page
      .locator(".workspace-grid")
      .evaluate((element) => getComputedStyle(element).gridTemplateColumns);
    expect(grid).toMatch(/^320px\s.+\s270px$/);
    if (process.env.CODEX_SKIN_SCREENSHOT_PATH) {
      await page.screenshot({ path: process.env.CODEX_SKIN_SCREENSHOT_PATH });
    }
  }
});

test("composer sends a real local message and exposes stop state", async ({
  page,
}) => {
  await page.goto("/");
  const input = page.getByLabel("给 Codex 发送消息");
  await input.fill("验证 QQ 2006 皮肤");
  await page.getByRole("button", { name: "发送(S)" }).click();
  await expect(page.getByText("验证 QQ 2006 皮肤")).toBeVisible();
  await expect(page.getByRole("button", { name: "停止" })).toBeVisible();
});

test("narrow viewport uses accessible off-canvas rails", async ({
  page,
}, testInfo) => {
  test.skip(
    testInfo.project.name !== "chromium-narrow",
    "narrow contract only",
  );
  await page.goto("/");
  await page.getByRole("button", { name: "打开导航" }).click();
  await expect(page.getByTestId("left-rail")).toHaveClass(/panel-open/);
  await page.getByRole("button", { name: "关闭侧栏" }).click();
  await page.getByRole("button", { name: "打开 Codex 好友" }).click();
  await expect(page.getByTestId("right-rail")).toHaveClass(/panel-open/);
});
