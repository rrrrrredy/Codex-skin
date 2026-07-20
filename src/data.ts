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
  "hn",
  "hma",
  "lingmo",
  "notepal-app",
  "imgcook",
];

export const projects = [
  "showdex",
  "epubkit-electron",
  "anyicon",
  "prisma-schema",
  "image-agent",
];

export const codeBlocks = [
  `./node_modules/.bin/wrangler d1 execute haiker --remote --command \\\n"INSERT OR IGNORE INTO d1_migrations (name)\nVALUES ('0001_initial.sql'), ('0002_push_notifications.sql');"`,
  "./node_modules/.bin/wrangler d1 migrations list haiker --remote",
  "./node_modules/.bin/wrangler d1 migrations apply haiker --remote",
];
