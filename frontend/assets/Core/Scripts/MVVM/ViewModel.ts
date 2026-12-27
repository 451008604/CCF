export type VMWatchHandler = (newVal: any, oldVal: any, path: string) => void;

interface WatchEntry {
    handler: VMWatchHandler;
    thisObject?: Object;
}

/**
 * 响应式 ViewModel
 * 通过 Proxy 监听 state 属性变更（支持嵌套对象与点路径），自动通知订阅的 View 更新。
 */
export class ViewModel<T extends Record<string, any> = Record<string, any>> {
    private readonly _raw: T;
    private readonly _proxyCache = new WeakMap<object, any>();
    private readonly _watchers = new Map<string, Set<WatchEntry>>();
    public readonly state: T;

    constructor(initialState: T) {
        this._raw = initialState;
        this.state = this.createProxy(this._raw, "");
    }

    /**
     * 获取原始状态对象（用于快照或模板渲染上下文）
     */
    get rawState(): T {
        return this._raw;
    }

    /**
     * 按点路径读取属性值，如 `"hero.level"`
     */
    get(path: string): any {
        if (!path || path === "*") {
            return this._raw;
        }
        const parts = path.split(".");
        let cur: any = this._raw;
        for (const p of parts) {
            if (cur === null || cur === undefined || typeof cur !== "object") {
                return undefined;
            }
            cur = cur[p];
        }
        return cur;
    }

    /**
     * 按点路径设置属性值并触发响应式通知
     */
    set(path: string, value: any): boolean {
        if (!path) {
            return false;
        }
        const parts = path.split(".");
        let cur: any = this.state;
        for (let i = 0; i < parts.length - 1; i++) {
            const p = parts[i];
            if (cur[p] === null || cur[p] === undefined || typeof cur[p] !== "object") {
                cur[p] = {};
            }
            cur = cur[p];
        }
        cur[parts[parts.length - 1]] = value;
        return true;
    }

    /**
     * 批量更新顶层字段
     */
    patch(partial: Partial<T>): void {
        for (const key of Object.keys(partial) as Array<keyof T>) {
            this.state[key] = partial[key] as T[keyof T];
        }
    }

    /**
     * 监听指定路径变更（传 `"*"` 监听任意属性变更，支持逗号分隔多个路径）
     * @param path 属性路径，如 `"gold"`、`"player.hp"`、`"level,gold"` 或 `"*"`
     * @param handler 变更回调
     * @param thisObject 回调作用域
     * @param immediate 是否立即触发一次回调，默认 true
     * @returns 取消订阅函数
     */
    watch(path: string, handler: VMWatchHandler, thisObject?: Object, immediate: boolean = true): () => void {
        const paths = this.normalizePaths(path);
        const entries: Array<{ key: string; entry: WatchEntry }> = [];

        for (const key of paths) {
            let set = this._watchers.get(key);
            if (!set) {
                set = new Set();
                this._watchers.set(key, set);
            }
            const entry: WatchEntry = { handler, thisObject };
            set.add(entry);
            entries.push({ key, entry });
        }

        if (immediate) {
            const initPath = paths.length === 1 ? paths[0] : "*";
            const initVal = this.get(initPath);
            handler.call(thisObject, initVal, initVal, initPath);
        }

        return () => {
            for (const { key, entry } of entries) {
                const set = this._watchers.get(key);
                if (set) {
                    set.delete(entry);
                    if (set.size === 0) {
                        this._watchers.delete(key);
                    }
                }
            }
        };
    }

    /**
     * 取消某个作用域在此 ViewModel 上的所有监听
     */
    unwatchByTarget(thisObject: Object): void {
        this._watchers.forEach((set, key) => {
            for (const entry of Array.from(set)) {
                if (entry.thisObject === thisObject) {
                    set.delete(entry);
                }
            }
            if (set.size === 0) {
                this._watchers.delete(key);
            }
        });
    }

    /**
     * 清空所有监听
     */
    clearWatchers(): void {
        this._watchers.clear();
    }

    private normalizePaths(path: string): string[] {
        const trimmed = (path || "*").trim();
        if (!trimmed || trimmed === "*") {
            return ["*"];
        }
        return trimmed.split(",").map(p => p.trim()).filter(Boolean);
    }

    private createProxy<O extends object>(target: O, prefix: string): O {
        const cached = this._proxyCache.get(target);
        if (cached) {
            return cached;
        }
        const self = this;
        const proxy = new Proxy(target, {
            get(obj, prop, receiver) {
                const val = Reflect.get(obj, prop, receiver);
                if (typeof prop === "string" && val !== null && typeof val === "object") {
                    const childPrefix = prefix ? `${prefix}.${prop}` : prop;
                    return self.createProxy(val, childPrefix);
                }
                return val;
            },
            set(obj, prop, value, receiver) {
                if (typeof prop !== "string") {
                    return Reflect.set(obj, prop, value, receiver);
                }
                const oldVal = Reflect.get(obj, prop, receiver);
                if (Object.is(oldVal, value)) {
                    return true;
                }
                const ok = Reflect.set(obj, prop, value, receiver);
                if (ok) {
                    const fullPath = prefix ? `${prefix}.${prop}` : prop;
                    self.notify(fullPath, value, oldVal);
                }
                return ok;
            }
        });
        this._proxyCache.set(target, proxy);
        return proxy;
    }

    private notify(changedPath: string, newVal: any, oldVal: any): void {
        const notified = new Set<WatchEntry>();

        const emitFor = (watchKey: string, val: any, prev: any) => {
            const set = this._watchers.get(watchKey);
            if (!set) return;
            for (const entry of Array.from(set)) {
                if (notified.has(entry)) continue;
                notified.add(entry);
                entry.handler.call(entry.thisObject, val, prev, changedPath);
            }
        };

        // 1. 精确路径匹配
        emitFor(changedPath, newVal, oldVal);

        // 2. 父路径匹配（如监听 "player"，当 "player.level" 变更时触发）
        const parts = changedPath.split(".");
        for (let i = parts.length - 1; i > 0; i--) {
            const parentPath = parts.slice(0, i).join(".");
            const parentVal = this.get(parentPath);
            emitFor(parentPath, parentVal, parentVal);
        }

        // 3. 通配符 "*" 匹配
        emitFor("*", this._raw, this._raw);
    }
}
