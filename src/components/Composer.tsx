import { useState } from "react";
import { RetroIcon } from "../icons";

type ComposerProps = {
  busy: boolean;
  onSend: (message: string) => void;
  onStop: () => void;
};

export function Composer({ busy, onSend, onStop }: ComposerProps) {
  const [value, setValue] = useState("要求后续变更");
  const [model, setModel] = useState("5.6 Sol 高");
  const [modelOpen, setModelOpen] = useState(false);
  const submit = () => {
    if (busy) {
      onStop();
      return;
    }
    const message = value.trim();
    if (!message) return;
    onSend(message);
    setValue("");
  };

  return (
    <div className="composer" data-testid="composer">
      <div className="composer-toolbar">
        <button type="button">
          <RetroIcon name="smile" size={21} />
          <span>表情</span>
        </button>
        <button type="button">
          <RetroIcon name="image" size={21} />
          <span>图片</span>
        </button>
        <button type="button">
          <RetroIcon name="attachment" size={21} />
          <span>附件</span>
        </button>
        <button
          aria-label="更多附件选项"
          className="tiny-chevron"
          type="button"
        >
          ⌄
        </button>
        <button aria-label="快捷动作" className="quick-action" type="button">
          <RetroIcon name="bolt" size={22} />
        </button>
      </div>
      <label className="composer-input">
        <span className="sr-only">给 Codex 发送消息</span>
        <textarea
          aria-label="给 Codex 发送消息"
          onChange={(event) => setValue(event.target.value)}
          onKeyDown={(event) => {
            if (event.key === "Enter" && !event.shiftKey) {
              event.preventDefault();
              submit();
            }
          }}
          placeholder="向 Codex 描述下一步..."
          value={value}
        />
      </label>
      <div className="composer-footer">
        <div className="composer-tools">
          <span aria-hidden="true" className="type-tool">
            A
          </span>
          <RetroIcon name="smile" size={19} />
          <span>⌄</span>
        </div>
        <div
          className="model-select"
          onKeyDown={(event) => {
            if (event.key === "Escape") setModelOpen(false);
          }}
        >
          <RetroIcon name="bolt" size={18} />
          <button
            aria-expanded={modelOpen}
            aria-haspopup="menu"
            onClick={() => setModelOpen((open) => !open)}
            type="button"
          >
            {model}⌄
          </button>
          {modelOpen ? (
            <div aria-label="模型选择" className="model-menu" role="menu">
              {["5.6 Sol 高", "5.6 Terra 中"].map((option) => (
                <button
                  aria-current={option === model ? "true" : undefined}
                  key={option}
                  onClick={() => {
                    setModel(option);
                    setModelOpen(false);
                  }}
                  role="menuitem"
                  type="button"
                >
                  {option}
                </button>
              ))}
            </div>
          ) : null}
        </div>
        <button
          className={`send-button ${busy ? "stop-button" : ""}`}
          onClick={submit}
          type="button"
        >
          <span>{busy ? "停止" : "发送(S)"}</span>
          <i aria-hidden="true">⌄</i>
        </button>
      </div>
    </div>
  );
}
