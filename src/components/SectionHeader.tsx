import type { ReactNode } from "react";

type SectionHeaderProps = {
  children: ReactNode;
  collapsed?: boolean;
  onToggle?: () => void;
};

export function SectionHeader({
  children,
  collapsed = false,
  onToggle,
}: SectionHeaderProps) {
  if (!onToggle) return <div className="section-header">{children}</div>;
  return (
    <button
      aria-expanded={!collapsed}
      className="section-header section-toggle"
      onClick={onToggle}
      type="button"
    >
      <span>{children}</span>
      <span aria-hidden="true" className="section-chevron">
        {collapsed ? "⌄" : "⌃"}
      </span>
    </button>
  );
}
