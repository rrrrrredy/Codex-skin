import { useEffect, useState } from "react";
import { RetroIcon } from "../icons";

type CodeBlockProps = { code: string };

export function CodeBlock({ code }: CodeBlockProps) {
  const [copied, setCopied] = useState(false);
  useEffect(() => {
    if (!copied) return;
    const timer = window.setTimeout(() => setCopied(false), 1400);
    return () => window.clearTimeout(timer);
  }, [copied]);

  const copy = async () => {
    await navigator.clipboard.writeText(code);
    setCopied(true);
  };

  return (
    <div className="code-block">
      <span className="code-language">bash</span>
      <button
        aria-label={copied ? "已复制" : "复制代码"}
        className="copy-button"
        onClick={copy}
        title={copied ? "已复制" : "复制"}
        type="button"
      >
        <RetroIcon name="copy" size={19} />
      </button>
      <pre>
        <code>{code}</code>
      </pre>
    </div>
  );
}
