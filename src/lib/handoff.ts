/**
 * 设备间续播（「流转」）——共享类型与小工具。
 *
 * 设计取舍：
 * - 待续播状态只放服务端内存（见 app/api/handoff/route.ts），不落库、不登录：
 *   手机和电脑访问的是同一个 Next 进程，内存足够；进程重启丢一条待续播记录无伤大雅。
 * - 设备身份存 localStorage：同一浏览器多次打开算同一台设备，发起方不会收到自己发的提示。
 * - 两台设备各自的「点播源」在 localStorage 里，可能不一致；
 *   因此流转时把源地址/详情页模板/源名一起带上，另一台设备即使没有这个源自建项也能解析。
 */

export interface HandoffState {
  /** 一次流转的唯一 id：同一台设备连续点会换新 id，旧的提示随之失效 */
  sessionId: string;
  deviceId: string;
  /** 展示用设备名，如「手机」「电脑」 */
  deviceLabel: string;
  title: string;
  sourceKey: string;
  /** 发起方的源地址（自定义源在另一台设备上可能不存在） */
  sourceUrl?: string;
  sourceDetail?: string;
  sourceName?: string;
  vodId: string;
  index: number;
  /** 当前播放地址 */
  url: string;
  /** 发起时刻的播放位置（秒） */
  position: number;
  duration: number;
  createdAt: number;
}

/** 待续播状态的存活时长：超过即视为过期，不再弹提示 */
export const HANDOFF_TTL_MS = 30 * 60 * 1000;

const DEVICE_KEY = 'libretv-handoff-device';

/** 读取（必要时生成）本设备 id：localStorage 不可用时退回会话级随机 id */
export function readHandoffDeviceId(): string {
  try {
    const saved = localStorage.getItem(DEVICE_KEY);
    if (saved) return saved;
    const id = `dev-${Math.random().toString(36).slice(2, 10)}${Date.now().toString(36)}`;
    localStorage.setItem(DEVICE_KEY, id);
    return id;
  } catch {
    return 'dev-temp';
  }
}

/** 按 UA 猜一个可读设备名，仅用于提示文案 */
export function detectHandoffDeviceLabel(): string {
  if (typeof navigator === 'undefined') return '设备';
  const ua = navigator.userAgent;
  if (/iPhone|Android.*Mobile|Windows Phone/i.test(ua)) return '手机';
  if (/iPad|Android(?!.*Mobile)/i.test(ua)) return '平板';
  return '电脑';
}

/** 拼出在另一台设备上继续播放的地址（/watch 已支持 position 参数直接定位） */
export function buildHandoffWatchPath(s: HandoffState): string {
  const sp = new URLSearchParams();
  sp.set('source', s.sourceKey);
  if (s.vodId) sp.set('id', s.vodId);
  if (s.index > 0) sp.set('index', String(s.index));
  sp.set('title', s.title);
  if (s.url) sp.set('url', s.url);
  if (s.sourceUrl) sp.set('sourceUrl', s.sourceUrl);
  if (s.sourceDetail) sp.set('detail', s.sourceDetail);
  if (s.sourceName) sp.set('sourceName', s.sourceName);
  sp.set('position', String(Math.max(0, Math.floor(s.position))));
  return `/watch?${sp.toString()}`;
}