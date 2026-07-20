import { useState } from "react";
import { CommandBar } from "./components/CommandBar";
import { ConversationPane } from "./components/ConversationPane";
import { LeftRail } from "./components/LeftRail";
import { RightRail } from "./components/RightRail";
import { StatusBar } from "./components/StatusBar";
import { TitleBar } from "./components/TitleBar";

export function App() {
  const [activeId, setActiveId] = useState("new-task");
  const [title, setTitle] = useState("优化 KV 读写成本");
  const [leftOpen, setLeftOpen] = useState(false);
  const [rightOpen, setRightOpen] = useState(false);
  const select = (id: string, label: string) => {
    setActiveId(id);
    if (id.startsWith("project:") || id.startsWith("task:")) setTitle(label);
  };

  return (
    <div className="codex-window">
      <TitleBar
        onToggleLeft={() => setLeftOpen((value) => !value)}
        onToggleRight={() => setRightOpen((value) => !value)}
        title={title}
      />
      <CommandBar activeId={activeId} onSelect={select} />
      <div className="workspace-grid">
        <LeftRail
          activeId={activeId}
          isOpen={leftOpen}
          onClose={() => setLeftOpen(false)}
          onSelect={select}
        />
        <ConversationPane title={title} />
        <RightRail isOpen={rightOpen} onClose={() => setRightOpen(false)} />
      </div>
      {leftOpen || rightOpen ? (
        <button
          aria-label="关闭侧栏"
          className="panel-scrim"
          onClick={() => {
            setLeftOpen(false);
            setRightOpen(false);
          }}
          type="button"
        />
      ) : null}
      <StatusBar />
    </div>
  );
}
