import { primaryNav } from "../data";
import { RetroIcon } from "../icons";

type CommandBarProps = {
  activeId: string;
  onSelect: (id: string, label: string) => void;
};

export function CommandBar({ activeId, onSelect }: CommandBarProps) {
  return (
    <nav aria-label="Codex 主命令" className="command-bar">
      {primaryNav.map((item) => (
        <button
          aria-current={activeId === item.id ? "page" : undefined}
          className="command-button"
          key={item.id}
          onClick={() => onSelect(item.id, item.label)}
          title={item.label}
          type="button"
        >
          <RetroIcon name={item.icon} size={34} />
          <span>{item.label}</span>
        </button>
      ))}
    </nav>
  );
}
