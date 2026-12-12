import { NextResponse } from 'next/server';
import { guardRequest, jsonError } from '@/lib/api-guard';
import { HANDOFF_TTL_MS, type HandoffState } from '@/lib/handoff';

export const runtime = 'nodejs';
export const dynamic = 'force-dynamic';

/**
 * 设备间续播（「流转」）状态交换。
 *
 * 手机看一半想换到电脑：发起方 POST {action:'push'} 把「片名 + 播放地址 + 进度」交上来，
 * 其他设备上的 LibreTV 页面通过 GET 轮询拿到，弹一条「继续播放」提示；
 * 点击后 POST {action:'claim'} 认领，发起方与认领方都不会再被同一条反复提示。
 *
 * 只存内存不落库：单进程单机场景（同一台电脑跑服务，手机/电脑都连它）足够，
 * 服务重启丢一条待续播记录不影响播放本身。状态全局只保留最近一条，避免多处提示打架。
 */

/** 认领记录：`deviceId:sessionId`，用于「同一条不再提示同一台设备」 */
const claimed = new Set<string>();

let latest: HandoffState | null = null;

function fresh(state: HandoffState | null): HandoffState | null {
  if (!state) return null;
  if (Date.now() - state.createdAt > HANDOFF_TTL_MS) {
    latest = null;
    return null;
  }
  return state;
}

function isClaimed(deviceId: string, sessionId: string): boolean {
  return claimed.has(`${deviceId}:${sessionId}`);
}

/** 读当前待续播状态；本机发起或已认领的返回 null */
export async function GET(req: Request) {
  const guarded = guardRequest(req);
  if (guarded) return guarded;

  const deviceId = new URL(req.url).searchParams.get('deviceId') || '';
  const state = fresh(latest);
  if (!state) return NextResponse.json({ state: null }, { headers: { 'Cache-Control': 'no-store' } });
  if (state.deviceId === deviceId) {
    return NextResponse.json({ state: null }, { headers: { 'Cache-Control': 'no-store' } });
  }
  if (deviceId && isClaimed(deviceId, state.sessionId)) {
    return NextResponse.json({ state: null }, { headers: { 'Cache-Control': 'no-store' } });
  }
  return NextResponse.json({ state }, { headers: { 'Cache-Control': 'no-store' } });
}

interface HandoffBody extends Partial<HandoffState> {
  action?: 'push' | 'claim' | 'cancel';
}

export async function POST(req: Request) {
  const guarded = guardRequest(req);
  if (guarded) return guarded;

  let body: HandoffBody;
  try {
    body = (await req.json()) as HandoffBody;
  } catch {
    return jsonError('无效请求体', 400);
  }

  const deviceId = typeof body.deviceId === 'string' ? body.deviceId.slice(0, 64) : '';
  if (!deviceId) return jsonError('缺少 deviceId', 400);

  if (body.action === 'claim') {
    const sessionId = typeof body.sessionId === 'string' ? body.sessionId : '';
    if (!sessionId) return jsonError('缺少 sessionId', 400);
    claimed.add(`${deviceId}:${sessionId}`);
    // 认领后立刻清空：另一台设备再打开时不该看到「已在此播放」的旧提示
    if (latest?.sessionId === sessionId) latest = null;
    return NextResponse.json({ ok: true });
  }

  if (body.action === 'cancel') {
    const sessionId = typeof body.sessionId === 'string' ? body.sessionId : '';
    if (!sessionId || latest?.sessionId === sessionId) latest = null;
    return NextResponse.json({ ok: true });
  }

  // 默认 push：校验必要字段后覆盖上一条
  const url = typeof body.url === 'string' ? body.url : '';
  const title = typeof body.title === 'string' ? body.title : '';
  if (!url || !title) return jsonError('缺少 url 或 title', 400);

  latest = {
    sessionId:
      typeof body.sessionId === 'string' && body.sessionId
        ? body.sessionId
        : `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 8)}`,
    deviceId,
    deviceLabel: (typeof body.deviceLabel === 'string' && body.deviceLabel) || '设备',
    title: title.slice(0, 200),
    sourceKey: typeof body.sourceKey === 'string' ? body.sourceKey : '',
    sourceUrl: typeof body.sourceUrl === 'string' ? body.sourceUrl : undefined,
    sourceDetail: typeof body.sourceDetail === 'string' ? body.sourceDetail : undefined,
    sourceName: typeof body.sourceName === 'string' ? body.sourceName : undefined,
    vodId: typeof body.vodId === 'string' ? body.vodId : '',
    index: Number.isFinite(body.index) ? Math.max(0, Math.trunc(body.index as number)) : 0,
    url,
    position: Number.isFinite(body.position) ? Math.max(0, Math.floor(body.position as number)) : 0,
    duration: Number.isFinite(body.duration) ? Math.max(0, Math.floor(body.duration as number)) : 0,
    createdAt: Date.now(),
  };

  // 只保留最近的认领记录，避免长时间运行后 Set 无限增长
  if (claimed.size > 200) claimed.clear();

  return NextResponse.json({ ok: true, sessionId: latest.sessionId }, { headers: { 'Cache-Control': 'no-store' } });
}