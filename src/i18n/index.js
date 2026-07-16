/**
 * Homer i18n 插件
 * 仅中文（zh-CN）。提供全局 $t() 翻译函数。
 */
import zhCN from "./zh-CN.js";

const messages = zhCN;

// 按 dot-path 查找；缺失时返回 key 本身（开发模式告警，便于发现拼写错误）
function t(key) {
  const keys = key.split(".");
  let value = messages;
  for (const k of keys) {
    value = value?.[k];
  }
  if (value === undefined) {
    if (import.meta.env?.DEV) console.warn(`[i18n] missing key: ${key}`);
    return key;
  }
  return value;
}

export { t };

export default {
  install(app) {
    app.config.globalProperties.$t = t;
  },
};
