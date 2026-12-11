// Lightweight React Native Web shim used ONLY by Vite browser preview.
// Native iOS/Android builds use the real `react-native` package directly.
import React from "react";

export function SafeAreaView({ style, children }) {
  return (
    <div style={{ display: "flex", flexDirection: "column", boxSizing: "border-box", ...style }}>
      {children}
    </div>
  );
}

export function View({ style, testID, children }) {
  return (
    <div data-testid={testID} style={{ display: "flex", flexDirection: "column", boxSizing: "border-box", ...style }}>
      {children}
    </div>
  );
}

export function ScrollView({ style, contentContainerStyle, children }) {
  return (
    <div style={{ overflowY: "auto", WebkitOverflowScrolling: "touch", boxSizing: "border-box", ...style }}>
      <div style={{ display: "flex", flexDirection: "column", boxSizing: "border-box", ...contentContainerStyle }}>
        {children}
      </div>
    </div>
  );
}

export function Text({ style, children }) {
  return (
    <span style={{ boxSizing: "border-box", ...style }}>
      {children}
    </span>
  );
}

export function Pressable({ style, onPress, disabled, accessibilityLabel, children }) {
  return (
    <button
      type="button"
      disabled={disabled}
      aria-label={accessibilityLabel}
      onClick={() => !disabled && onPress && onPress()}
      style={{
        display: "flex",
        flexDirection: "column",
        alignItems: "center",
        justifyContent: "center",
        border: "none",
        cursor: disabled ? "not-allowed" : "pointer",
        opacity: disabled ? 0.55 : 1,
        fontFamily: "inherit",
        boxSizing: "border-box",
        ...style,
      }}
    >
      {children}
    </button>
  );
}

export function TextInput({ style, value, placeholder, onChangeText, multiline }) {
  if (multiline) {
    return (
      <textarea
        value={value ?? ""}
        placeholder={placeholder}
        rows={3}
        onChange={(e) => onChangeText && onChangeText(e.target.value)}
        style={{
          fontFamily: "inherit",
          boxSizing: "border-box",
          outline: "none",
          ...style,
        }}
      />
    );
  }
  return (
    <input
      type="text"
      value={value ?? ""}
      placeholder={placeholder}
      onChange={(e) => onChangeText && onChangeText(e.target.value)}
      style={{
        fontFamily: "inherit",
        boxSizing: "border-box",
        outline: "none",
        ...style,
      }}
    />
  );
}

export function Switch({ value, onValueChange, accessibilityLabel }) {
  return (
    <button
      type="button"
      role="switch"
      aria-checked={Boolean(value)}
      aria-label={accessibilityLabel ?? "GPS Switch"}
      onClick={() => onValueChange && onValueChange(!value)}
      style={{
        width: "48px",
        height: "28px",
        borderRadius: "14px",
        border: "none",
        padding: "3px",
        cursor: "pointer",
        backgroundColor: value ? "#10b981" : "#94a3b8",
        display: "flex",
        alignItems: "center",
        justifyContent: value ? "flex-end" : "flex-start",
        transition: "background-color 0.15s ease",
      }}
    >
      <span
        style={{
          width: "22px",
          height: "22px",
          borderRadius: "11px",
          backgroundColor: "#ffffff",
          boxShadow: "0 1px 3px rgba(0,0,0,0.25)",
        }}
      />
    </button>
  );
}

export const Linking = {
  openURL: async (url) => {
    if (typeof window !== "undefined") {
      if (url.startsWith("http://") || url.startsWith("https://")) {
        window.open(url, "_blank", "noopener,noreferrer");
      } else {
        window.location.href = url;
      }
    }
  },
};
