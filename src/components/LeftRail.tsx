import { useMemo, useState } from "react";
import { pinnedWorkspaces, primaryNav, projects } from "../data";
import { RetroIcon } from "../icons";
import { SectionHeader } from "./SectionHeader";

type LeftRailProps = {
  activeId: string;
  isOpen: boolean;
  onClose: () => void;
  onSelect: (id: string, label: string) => void;
};
type FolderListProps = {
  items: string[];
  query: string;
  onSelect: (name: string) => void;
};

function FolderList({ items, query, onSelect }: FolderListProps) {
  const normalized = query.trim().toLocaleLowerCase();
  const filtered = useMemo(
    () => items.filter((item) => item.toLocaleLowerCase().includes(normalized)),
    [items, normalized],
  );
  return (
    <div className="folder-list">
      {filtered.map((item) => (
        <button
          className="folder-row"
          key={item}
          onClick={() => onSelect(item)}
          type="button"
        >
          <RetroIcon name="folder" size={23} />
          <span>{item}</span>
        </button>
      ))}
    </div>
  );
}

export function LeftRail({
  activeId,
  isOpen,
  onClose,
  onSelect,
}: LeftRailProps) {
  const [query, setQuery] = useState("");
  const [pinnedCollapsed, setPinnedCollapsed] = useState(false);
  const [projectsCollapsed, setProjectsCollapsed] = useState(false);
  const openFolder = (name: string) => {
    onSelect(`project:${name}`, name);
    onClose();
  };

  return (
    <aside
      className={`left-rail bevel-panel ${isOpen ? "panel-open" : ""}`}
      data-testid="left-rail"
    >
      <div className="panel-heading brand-heading">
        <div aria-hidden="true" className="mini-mark">
          &gt;_
        </div>
        <strong>Codex</strong>
        <button
          aria-label="关闭导航"
          className="panel-close"
          onClick={onClose}
          type="button"
        >
          ⌃
        </button>
      </div>
      <nav aria-label="任务导航" className="side-nav">
        {primaryNav.map((item) => (
          <button
            aria-current={activeId === item.id ? "page" : undefined}
            className={`side-nav-row ${activeId === item.id ? "selected" : ""}`}
            key={item.id}
            onClick={() => {
              onSelect(item.id, item.label);
              onClose();
            }}
            type="button"
          >
            <RetroIcon name={item.icon} size={23} />
            <span>{item.label}</span>
          </button>
        ))}
      </nav>
      <SectionHeader
        collapsed={pinnedCollapsed}
        onToggle={() => setPinnedCollapsed((value) => !value)}
      >
        置顶
      </SectionHeader>
      {pinnedCollapsed ? null : (
        <FolderList
          items={pinnedWorkspaces}
          onSelect={openFolder}
          query={query}
        />
      )}
      <SectionHeader
        collapsed={projectsCollapsed}
        onToggle={() => setProjectsCollapsed((value) => !value)}
      >
        项目
      </SectionHeader>
      {projectsCollapsed ? null : (
        <FolderList items={projects} onSelect={openFolder} query={query} />
      )}
      <SectionHeader>展开显示</SectionHeader>
      <SectionHeader>任务</SectionHeader>
      <button
        className="current-task"
        onClick={() => onSelect("task:wechat", "微信发送 hello world")}
        type="button"
      >
        微信发送 hello world
      </button>
      <div className="account-card">
        <div aria-hidden="true" className="account-avatar">
          &gt;_
        </div>
        <div>
          <strong>Song Luo</strong>
          <span>
            <i className="online-dot" />
            在线 <small>⌄</small>
          </span>
        </div>
      </div>
      <label className="rail-search">
        <RetroIcon name="search" size={20} />
        <span className="sr-only">搜索任务和项目</span>
        <input
          onChange={(event) => setQuery(event.target.value)}
          placeholder="搜索..."
          type="search"
          value={query}
        />
      </label>
    </aside>
  );
}
