'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { useRouter } from 'next/navigation';
import {
  buildHandoffWatchPath,
  detectHandoffDeviceLabel,
  HANDOFF_TTL_MS,
  readHandoffDeviceId,
  type HandoffState,
} from '@/lib/handoff';
import { formatTime } from '@/lib/utils';
import { Icon } from '@/components/icon';

/**
 * 全站常驻的「续播提示」条。
 *
 * 场景：手机上看一半，点播放页的「流转」把进度交给服务端；
 * 电脑上只要开着任意 LibreTV 页面，这里就会在 4 秒内弹出「继续播放」。
 *
 * 轮询而不是长连接：一次请求几百字节，4 秒一次对局域网毫无压力，
 * 也避开了 SSE/WebSocket 在反向代理下的兼容问题。
 */
const POLL_MS = 4000;

export function HandoffBanner() {
  const router = useRouter();
  const [state, setState] = useState<HandoffState | null>(null);
  const deviceIdRef = useRef('');
  const labelRef = useRef('设备');

  useEffect(() => {
    deviceIdRef.current = readHandoffDeviceId();
    labelRef.current = detectHandoffDeviceLabel();
  }, []);

  const poll = useCallback(async () => {
    const deviceId = deviceIdRef.current;
    if (!deviceId) return;
    try {
      const res = await fetch(`/api/handoff?deviceId=${encodeURIComponent(deviceId)}`, {
        cache: 'no-store',
      });
      if (!res.ok) return;
      const data = (await res.json()) as { state: HandoffState | null };
      const next = data.state;
      // 过期的不显示；同一台设备自己发起的也不显示
      if (!next || next.deviceId === deviceId || Date.now() - next.createdAt > HANDOFF_TTL_MS) {
        setState(null);
        return;
      }
      setState(next);
    } catch {
      // 网络抖动忽略，下一轮再试
    }
  }, []);

  useEffect(() => {
    // 等 deviceId 落定再开始轮询
    const start = setTimeout(() => void poll(), 300);
    const timer = setInterval(() => void poll(), POLL_MS);
    // 切回标签页时立即补一次，别让用户等满一个轮询周期
    const onVisible = () => {
      if (document.visibilityState === 'visible') void poll();
    };
    document.addEventListener('visibilitychange', onVisible);
    return () => {
      clearTimeout(start);
      clearInterval(timer);
      document.removeEventListener('visibilitychange', onVisible);
    };
  }, [poll]);

  const claim = useCallback(
    async (target: HandoffState, thenPlay: boolean) => {
      setState(null);
      try {
        await fetch('/api/handoff', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            action: 'claim',
            deviceId: deviceIdRef.current,
            sessionId: target.sessionId,
          }),
        });
      } catch {
        // 认领失败不影响本机跳转
      }
      if (thenPlay) router.push(buildHandoffWatchPath(target));
    },
    [router]
  );

  if (!state) return null;

  const progress =
    state.duration > 0 ? `已看 ${Math.round((state.position / state.duration) * 100)}%` : '';

  return (
    <div className="fixed inset-x-3 bottom-3 sm:inset-x-auto sm:right-4 sm:bottom-4 z-[90] animate-slide-up">
      <div className="mx-auto max-w-md bg-surface-raised border border-line rounded-xl shadow-xl p-3 flex items-start gap-3">
        <span className="mt-0.5 shrink-0 text-info">
          <Icon name="link" className="w-5 h-5" />
        </span>
        <div className="min-w-0 flex-1">
          <p className="text-xs text-faint">
            {state.deviceLabel}正在播放{progress ? ` · ${progress}` : ''}
          </p>
          <p className="text-sm text-content font-medium truncate">{state.title}</p>
          <p className="text-xs text-muted mt-0.5">
            {formatTime(state.position)}
            {state.duration > 0 ? ` / ${formatTime(state.duration)}` : ''}
          </p>
          <div className="flex items-center gap-2 mt-2">
            <button className="btn-primary btn-sm" onClick={() => void claim(state, true)}>
              在这台{labelRef.current}上继续
            </button>
            <button className="btn-ghost btn-sm" onClick={() => void claim(state, false)}>
              忽略
            </button>
          </div>
        </div>
        <button
          className="p-1 -m-1 rounded text-faint hover:text-content hover:bg-hover transition-colors shrink-0"
          aria-label="关闭提示"
          onClick={() => void claim(state, false)}
        >
          <Icon name="close" className="w-4 h-4" />
        </button>
      </div>
    </div>
  );
}