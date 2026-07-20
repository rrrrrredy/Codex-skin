type TitleBarProps = {
  title: string;
  onToggleLeft: () => void;
  onToggleRight: () => void;
};

export function TitleBar({
  title,
  onToggleLeft,
  onToggleRight,
}: TitleBarProps) {
  return (
    <header className="title-bar" data-testid="title-bar">
      <button
        aria-label="打开导航"
        className="mobile-panel-toggle left-toggle"
        onClick={onToggleLeft}
        type="button"
      >
        ☰
      </button>
      <div aria-hidden="true" className="app-mark">
        <span>&gt;</span>
        <span>_</span>
      </div>
      <h1>{`Codex 2006 - ${title}`}</h1>
      <button
        aria-label="打开 Codex 好友"
        className="mobile-panel-toggle right-toggle"
        onClick={onToggleRight}
        type="button"
      >
        ☺
      </button>
      <div aria-label="窗口控制" className="window-controls" role="group">
        <button
          aria-label="最小化"
          className="window-control minimize"
          type="button"
        >
          <span />
        </button>
        <button
          aria-label="最大化"
          className="window-control maximize"
          type="button"
        >
          <span />
        </button>
        <button
          aria-label="关闭"
          className="window-control close"
          type="button"
        >
          <span />
        </button>
      </div>
    </header>
  );
}
