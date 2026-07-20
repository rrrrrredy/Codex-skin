import type { ReactNode } from "react";
import type { IconName } from "./data";

type RetroIconProps = {
  name: IconName;
  size?: number;
  className?: string;
  title?: string;
};

const stroke = {
  stroke: "#174d96",
  strokeWidth: 1.35,
  strokeLinecap: "round" as const,
  strokeLinejoin: "round" as const,
};

function Folder() {
  return (
    <>
      <path d="M2.5 7.4h19v12.2H2.5z" fill="url(#gold)" {...stroke} />
      <path d="M3 7.5V4.8h7l2 2.6" fill="#ffd36b" {...stroke} />
      <path d="M4.2 9.1h16" stroke="#fff4b6" strokeWidth="1" />
    </>
  );
}

function Document({ pencil = false }: { pencil?: boolean }) {
  return (
    <>
      <path d="M5 2.8h10.5l4 4v14.1H5z" fill="#f8fbff" {...stroke} />
      <path d="M15.5 2.8v4h4" fill="#bedcff" {...stroke} />
      <path d="M8 10h8M8 13h7M8 16h5" stroke="#79a9dd" strokeWidth="1.2" />
      {pencil ? (
        <path
          d="m13.1 18.4 6.7-6.7 2 2-6.7 6.7-2.8.8z"
          fill="#f2b22e"
          {...stroke}
        />
      ) : null}
    </>
  );
}

function Calendar() {
  return (
    <>
      <rect
        x="3"
        y="4.5"
        width="18"
        height="17"
        rx="1.5"
        fill="#fff"
        {...stroke}
      />
      <path d="M3 8.5h18v4H3z" fill="#f3a22e" {...stroke} />
      <path d="M7 2.5v4M17 2.5v4" stroke="#315f9a" strokeWidth="2" />
      <path d="M7 14h3v3H7zM14 14h3v3h-3z" fill="#78aee9" />
    </>
  );
}

function Plugin() {
  return (
    <>
      <circle cx="12" cy="5" r="3.6" fill="#70bd2c" {...stroke} />
      <circle cx="19" cy="10" r="3.6" fill="#87cd33" {...stroke} />
      <circle cx="16.3" cy="18" r="3.6" fill="#5ca523" {...stroke} />
      <circle cx="7.2" cy="18" r="3.6" fill="#8dd638" {...stroke} />
      <circle cx="4.8" cy="10" r="3.6" fill="#acd94d" {...stroke} />
      <circle cx="12" cy="12" r="4" fill="#4a93e9" {...stroke} />
      <circle cx="10.7" cy="10.7" r="1.1" fill="#fff" />
    </>
  );
}

function Sites() {
  return (
    <>
      <rect
        x="2.5"
        y="3"
        width="16"
        height="12"
        rx="1.5"
        fill="#d8efff"
        {...stroke}
      />
      <path d="M5 6h11v6H5z" fill="#5e9ee8" />
      <path d="M8 18h6M11 15v3" {...stroke} />
      <circle cx="18" cy="17" r="4" fill="#6cb12d" {...stroke} />
      <path
        d="M15.5 17h5M18 14.5c-1 1.5-1 3.5 0 5M18 14.5c1 1.5 1 3.5 0 5"
        stroke="#fff"
        strokeWidth=".8"
      />
    </>
  );
}

function PullRequest() {
  return (
    <>
      <circle cx="6" cy="5" r="2.5" fill="#84bdf6" {...stroke} />
      <circle cx="6" cy="19" r="2.5" fill="#84bdf6" {...stroke} />
      <circle cx="18" cy="6" r="2.5" fill="#78ad41" {...stroke} />
      <path d="M6 7.5v9M9 12h4c3 0 5-2 5-4" fill="none" {...stroke} />
      <path d="m14.5 10 3.5-3.5 3 3" fill="none" {...stroke} />
    </>
  );
}

function Chat() {
  return (
    <>
      <path d="M3 4.5h15v11H9l-4.5 4v-4H3z" fill="url(#chat)" {...stroke} />
      <path d="M7 8h8M7 11h6" stroke="#fff" strokeWidth="1.4" />
      <circle cx="18" cy="17" r="4" fill="#f3b72c" {...stroke} />
    </>
  );
}

function Utility({ name }: { name: IconName }) {
  switch (name) {
    case "copy":
      return (
        <>
          <rect
            x="7"
            y="4"
            width="12"
            height="14"
            rx="1.5"
            fill="#f8fbff"
            {...stroke}
          />
          <path d="M5 8H3.5v12H15v-1.5" fill="none" {...stroke} />
        </>
      );
    case "terminal":
      return (
        <>
          <rect
            x="2.5"
            y="4"
            width="19"
            height="16"
            rx="2"
            fill="#3468a8"
            {...stroke}
          />
          <path
            d="m6 9 3 3-3 3M11 15h6"
            stroke="#baf9ff"
            strokeWidth="1.7"
            fill="none"
          />
        </>
      );
    case "star":
      return (
        <path
          d="m12 2.7 2.8 5.7 6.3.9-4.5 4.4 1 6.2-5.6-3-5.6 3 1-6.2-4.5-4.4 6.3-.9z"
          fill="#ffd13f"
          {...stroke}
        />
      );
    case "mail":
      return (
        <>
          <rect
            x="2.5"
            y="5"
            width="19"
            height="14"
            rx="1.5"
            fill="#f6fbff"
            {...stroke}
          />
          <path d="m4 7 8 6 8-6" fill="none" {...stroke} />
        </>
      );
    case "agents":
      return (
        <>
          <circle cx="8" cy="9" r="4" fill="#8dcc39" {...stroke} />
          <circle cx="16" cy="9" r="4" fill="#f2b72d" {...stroke} />
          <path
            d="M2.8 20c.5-4 2.3-6 5.2-6s4.7 2 5.2 6M10.8 20c.5-4 2.3-6 5.2-6s4.7 2 5.2 6"
            fill="#65a8ec"
            {...stroke}
          />
        </>
      );
    case "artifact":
      return (
        <>
          <path d="M3 7h18v13H3z" fill="#ffd56a" {...stroke} />
          <path d="M3 7h7l2-3h5l2 3" fill="#fff0ae" {...stroke} />
          <circle cx="17" cy="15" r="3" fill="#70b62d" />
        </>
      );
    case "shield":
      return (
        <path
          d="M12 2.5c2 1.7 4.5 2.5 7 2.5v6.5c0 4.5-2.8 7.8-7 10-4.2-2.2-7-5.5-7-10V5c2.5 0 5-.8 7-2.5z"
          fill="#77bd28"
          {...stroke}
        />
      );
    case "signal":
      return (
        <path
          d="M4 20h3v-4H4zm5 0h3v-8H9zm5 0h3V8h-3zm5 0h3V4h-3z"
          fill="#4f9fe9"
          {...stroke}
        />
      );
    case "search":
      return (
        <>
          <circle cx="10" cy="10" r="6" fill="#fff" {...stroke} />
          <path d="m14.5 14.5 6 6" {...stroke} />
        </>
      );
    case "smile":
      return (
        <>
          <circle cx="12" cy="12" r="9" fill="#ffd447" {...stroke} />
          <circle cx="9" cy="10" r="1" fill="#31517a" />
          <circle cx="15" cy="10" r="1" fill="#31517a" />
          <path d="M8 15c2.5 2 5.5 2 8 0" fill="none" {...stroke} />
        </>
      );
    case "image":
      return (
        <>
          <rect
            x="3"
            y="4"
            width="18"
            height="16"
            rx="1"
            fill="#eaf8ff"
            {...stroke}
          />
          <circle cx="8" cy="9" r="2" fill="#f4bf32" />
          <path d="m5 18 5-6 3 3 3-4 4 7z" fill="#72b640" {...stroke} />
        </>
      );
    case "attachment":
      return (
        <path
          d="M8 12.5 14.5 6a4 4 0 0 1 5.7 5.7l-8.4 8.4a6 6 0 1 1-8.5-8.5l8.4-8.4"
          fill="none"
          {...stroke}
          strokeWidth="2"
        />
      );
    case "bolt":
      return <path d="m14 2-8 12h6l-2 8 8-12h-6z" fill="#79c8ff" {...stroke} />;
    case "thumb-up":
    case "thumb-down":
      return (
        <path
          d={
            name === "thumb-up"
              ? "M4 10h4v10H4zm4 1 4-7c1-1 2 0 2 1v4h5c2 0 2 2 1.5 3.5L18 20H8z"
              : "M4 4h4v10H4zm4 9 4 7c1 1 2 0 2-1v-4h5c2 0 2-2 1.5-3.5L18 4H8z"
          }
          fill="#d9ebff"
          {...stroke}
        />
      );
    case "share":
      return (
        <>
          <circle cx="6" cy="12" r="2.5" fill="#83bdf4" {...stroke} />
          <circle cx="17.5" cy="6" r="2.5" fill="#83bdf4" {...stroke} />
          <circle cx="17.5" cy="18" r="2.5" fill="#83bdf4" {...stroke} />
          <path d="m8.2 10.8 7-3.6M8.2 13.2l7 3.6" {...stroke} />
        </>
      );
    default:
      return <circle cx="12" cy="12" r="8" fill="#7fb5eb" {...stroke} />;
  }
}

export function RetroIcon({
  name,
  size = 24,
  className,
  title,
}: RetroIconProps) {
  let body: ReactNode;
  if (name === "folder") body = <Folder />;
  else if (name === "document") body = <Document />;
  else if (name === "new-task") body = <Document pencil />;
  else if (name === "scheduled") body = <Calendar />;
  else if (name === "plugin") body = <Plugin />;
  else if (name === "sites") body = <Sites />;
  else if (name === "pull-request") body = <PullRequest />;
  else if (name === "chat") body = <Chat />;
  else body = <Utility name={name} />;

  return (
    <svg
      aria-hidden={title ? undefined : true}
      aria-label={title}
      className={className}
      height={size}
      viewBox="0 0 24 24"
      width={size}
    >
      <defs>
        <linearGradient id="gold" x1="0" x2="0" y1="0" y2="1">
          <stop stopColor="#fff1a1" />
          <stop offset=".48" stopColor="#f3b72c" />
          <stop offset="1" stopColor="#d58a18" />
        </linearGradient>
        <linearGradient id="chat" x1="0" x2="0" y1="0" y2="1">
          <stop stopColor="#fff4aa" />
          <stop offset="1" stopColor="#efaa23" />
        </linearGradient>
      </defs>
      {body}
    </svg>
  );
}
