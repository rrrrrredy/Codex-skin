export type NavItem = {
  id: string;
  label: string;
  icon: IconName;
};

export type IconName =
  | "new-task"
  | "scheduled"
  | "plugin"
  | "sites"
  | "pull-request"
  | "chat"
  | "folder"
  | "document"
  | "copy"
  | "terminal"
  | "star"
  | "mail"
  | "agents"
  | "artifact"
  | "shield"
  | "signal"
  | "search"
  | "smile"
  | "image"
  | "attachment"
  | "bolt"
  | "thumb-up"
  | "thumb-down"
  | "share";

export const primaryNav: NavItem[] = [
  { id: "new-task", label: "新建任务", icon: "new-task" },
  { id: "scheduled", label: "已安排", icon: "scheduled" },
  { id: "plugin", label: "插件", icon: "plugin" },
  { id: "sites", label: "站点", icon: "sites" },
  { id: "pull-request", label: "拉取请求", icon: "pull-request" },
  { id: "chat", label: "聊天", icon: "chat" },
];

export const pinnedWorkspaces = [
  "demo-home",
  "notes-lab",
  "desktop-kit",
  "sample-app",
  "asset-studio",
];

export const projects = [
  "task-board",
  "docs-viewer",
  "icon-kit",
  "schema-lab",
  "image-tools",
];

export const codeBlocks = [
  `./node_modules/.bin/wrangler d1 execute sample_db --remote --command \\\n"INSERT OR IGNORE INTO schema_migrations (name)\nVALUES ('0001_initial.sql'), ('0002_job_queue.sql');"`,
  "./node_modules/.bin/wrangler d1 migrations list sample_db --remote",
  "./node_modules/.bin/wrangler d1 migrations apply sample_db --remote",
];
