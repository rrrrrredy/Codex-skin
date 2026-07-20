import { useEffect, useState } from "react";
import { RetroIcon } from "../icons";

function formatTime(date: Date) {
  return new Intl.DateTimeFormat("zh-CN", {
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  }).format(date);
}

export function StatusBar() {
  const [time, setTime] = useState(() => formatTime(new Date()));
  useEffect(() => {
    const timer = window.setInterval(
      () => setTime(formatTime(new Date())),
      30_000,
    );
    return () => window.clearInterval(timer);
  }, []);
  return (
    <footer className="status-bar">
      <div aria-label="快捷入口" className="status-dock">
        <RetroIcon name="terminal" />
        <RetroIcon name="agents" />
        <RetroIcon name="star" />
        <RetroIcon name="mail" />
        <RetroIcon name="artifact" />
        <span className="status-mini-mark">&gt;_</span>
        <RetroIcon name="plugin" />
        <span className="layout-grid">▦</span>
      </div>
      <div className="system-status">
        <RetroIcon name="shield" size={21} />
        <strong>安全</strong>
        <RetroIcon name="signal" size={21} />
        <span>⌄</span>
        <RetroIcon name="plugin" size={20} />
        <time>{time}</time>
      </div>
    </footer>
  );
}
