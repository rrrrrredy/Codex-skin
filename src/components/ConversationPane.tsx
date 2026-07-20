import { useEffect, useRef, useState } from "react";
import { codeBlocks } from "../data";
import { RetroIcon } from "../icons";
import { CodeBlock } from "./CodeBlock";
import { Composer } from "./Composer";

type ConversationPaneProps = { title: string };
type ExtraMessage = { id: number; role: "user" | "assistant"; text: string };

export function ConversationPane({ title }: ConversationPaneProps) {
  const [messages, setMessages] = useState<ExtraMessage[]>([]);
  const [busy, setBusy] = useState(false);
  const timerRef = useRef<number | null>(null);
  useEffect(
    () => () => {
      if (timerRef.current) window.clearTimeout(timerRef.current);
    },
    [],
  );

  const send = (text: string) => {
    setMessages((items) => [...items, { id: Date.now(), role: "user", text }]);
    setBusy(true);
    timerRef.current = window.setTimeout(() => {
      setMessages((items) => [
        ...items,
        {
          id: Date.now() + 1,
          role: "assistant",
          text: "收到。我会先检查相关文件与测试，再给出可验证的变更。",
        },
      ]);
      setBusy(false);
    }, 850);
  };
  const stop = () => {
    if (timerRef.current) window.clearTimeout(timerRef.current);
    timerRef.current = null;
    setBusy(false);
  };

  return (
    <main className="conversation bevel-panel" data-testid="conversation">
      <div className="panel-heading conversation-heading">
        <RetroIcon name="document" size={25} />
        <strong>{title}</strong>
      </div>
      <div className="message-scroll">
        <article className="assistant-message">
          <p>结构确认没问题：</p>
          <ul>
            <li>
              <code>redeem_codes</code>、<code>push_tokens</code> 与 migration
              一致。
            </li>
            <li>
              <code>android_subscriptions</code> 多了 <code>free_trial</code>{" "}
              字段，这是后续的增量字段，不影响 baseline。
            </li>
            <li>
              <code>d1_migrations</code> 已存在，但缺少历史记录。
            </li>
          </ul>
          <p>现在补记录：</p>
          <CodeBlock code={codeBlocks[0]} />
          <p>然后：</p>
          <CodeBlock code={codeBlocks[1]} />
          <p>
            确认只显示 <code>0003_push_delivery_dedup.sql</code> 后，再运行：
          </p>
          <CodeBlock code={codeBlocks[2]} />
          <p>这不会影响现有业务数据。</p>
          <div className="message-meta">
            <button type="button">
              <RetroIcon name="thumb-up" size={17} />赞
            </button>
            <button type="button">
              <RetroIcon name="thumb-down" size={17} />踩
            </button>
            <button type="button">
              <RetroIcon name="share" size={17} />
              分享
            </button>
            <time>今天 22:48</time>
          </div>
        </article>
        {messages.map((message) => (
          <div className={`extra-message ${message.role}`} key={message.id}>
            <strong>{message.role === "user" ? "你" : "Codex 小蓝"}</strong>
            <p>{message.text}</p>
          </div>
        ))}
        {busy ? (
          <div aria-live="polite" className="typing-indicator">
            <i />
            <i />
            <i />
            <span>Codex 小蓝正在输入…</span>
          </div>
        ) : null}
      </div>
      <Composer busy={busy} onSend={send} onStop={stop} />
    </main>
  );
}
