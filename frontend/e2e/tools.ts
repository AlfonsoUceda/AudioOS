import type { Page } from "@playwright/test";

export type Tool = "Assistant" | "Speakers" | "Workflows" | "Export" | "History";

/** The studio shows one tool at a time. */
export const openTool = (page: Page, name: Tool) => page.getByRole("tab", { name }).click();
