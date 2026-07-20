import { useState } from "react";
import mascot from "../assets/codex-blue.png";
import avatar from "../assets/developer-avatar.png";
import { RetroIcon } from "../icons";
import { SectionHeader } from "./SectionHeader";

type RightRailProps = { isOpen: boolean; onClose: () => void };

export function RightRail({ isOpen, onClose }: RightRailProps) {
  const [friendsCollapsed, setFriendsCollapsed] = useState(false);
  const [query, setQuery] = useState("");
  return (
    <aside
      className={`right-rail ${isOpen ? "panel-open" : ""}`}
      data-testid="right-rail"
    >
      <section className="profile-card bevel-panel">
        <div className="panel-heading profile-heading">
          <span aria-hidden="true" className="circled-x">
            ×
          </span>
          <strong>Codex 好友</strong>
          <span className="heading-actions">↗</span>
          <button
            aria-label="关闭 Codex 好友"
            className="panel-close"
            onClick={onClose}
            type="button"
          >
            ×
          </button>
        </div>
        <div className="mascot-stage">
          <div aria-hidden="true" className="stage-stars">
            ✦ · ✧ · ✦
          </div>
          <img alt="原创蓝色终端机器人 Codex 小蓝" src={mascot} />
        </div>
        <div className="profile-status">
          <i className="online-dot" />
          <strong>Codex 小蓝</strong>
          <span>LV 07</span>
        </div>
        <p className="profile-bio">
          代码有问题？找我！
          <br />
          <strong>我是你的智能伙伴 Codex</strong>
          <br />
          陪你写代码、改 Bug，
          <br />
          查文档，超可靠哒！
        </p>
        <div
          aria-label="Codex 快捷入口"
          className="profile-actions"
          role="group"
        >
          <button title="终端" type="button">
            <RetroIcon name="terminal" />
          </button>
          <button title="收藏" type="button">
            <RetroIcon name="star" />
          </button>
          <button title="消息" type="button">
            <RetroIcon name="mail" />
          </button>
          <button title="Agents" type="button">
            <RetroIcon name="agents" />
          </button>
          <button title="Artifacts" type="button">
            <RetroIcon name="artifact" />
          </button>
        </div>
      </section>
      <section className="friends-card bevel-panel">
        <SectionHeader
          collapsed={friendsCollapsed}
          onToggle={() => setFriendsCollapsed((value) => !value)}
        >
          我的好友 (2/8)
        </SectionHeader>
        {friendsCollapsed ? null : (
          <>
            <div className="avatar-stage">
              <div aria-hidden="true" className="stage-stars">
                ✦　·　✧
                <br />
                　✧　○
                <br />
                ·　✦　·
              </div>
              <img alt="原创像素开发者形象" src={avatar} />
            </div>
            <label className="friend-search">
              <span className="sr-only">查找 Agent</span>
              <input
                onChange={(event) => setQuery(event.target.value)}
                placeholder="查找好友..."
                type="search"
                value={query}
              />
              <RetroIcon name="search" size={21} />
            </label>
          </>
        )}
      </section>
    </aside>
  );
}
