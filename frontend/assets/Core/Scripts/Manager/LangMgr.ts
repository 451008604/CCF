import { assetManager, Director, director, JsonAsset, sys, System } from "cc";
import { EDITOR } from "cc/env";
import { FrameEnumEventMsgID } from "../FrameEnum";

/**
 * 多语言管理器
 */
export class LangMgr {
    private constructor() {
        if (!EDITOR) {
            director.once(Director.EVENT_AFTER_SCENE_LAUNCH, this.init, this);
        }
    }
    static readonly instance: LangMgr = new LangMgr();

    // 记录已加载的分包及其语言
    private loadedBundles: Record<string, Set<string>> = {};
    // 当前选择的语言
    private curLang: string;
    // 缓存的语言数据
    private langData: Record<string, Record<string, string>> = {};
    // 同一分包和语言只保留一个进行中的加载任务。
    private loadingLanguages: Record<string, Map<string, Promise<void>>> = {};

    private async init() {
        const curLang = app.storage.getText("language") || sys.language || "zh";
        await this.changeLang(curLang);
    }

    /**
     * 获取当前语言
     */
    get lang(): string {
        return this.curLang;
    }

    /**
     * 更改当前语言Code，并刷新已显示的语言内容
     * @param langCode 语言Code
     */
    async changeLang(langCode: string) {
        if (this.curLang != langCode) {
            this.curLang = langCode;

            await Promise.all(
                Object.keys(this.loadedBundles).map(async bundleName => {
                    await this.loadLanguageData(bundleName, langCode);
                })
            );

            app.storage.setData("language", langCode);
            app.event.send(FrameEnumEventMsgID.LangChange);
        }
    }

    /**
     * 异步加载指定分包的语言数据
     * @param bundleName 分包名称
     * @param langCode 语言Code
     */
    async loadLanguageData(bundleName: string, langCode?: string) {
        const targetLang = langCode || this.curLang || app.storage.getText("language") || sys.language || "zh";
        if (!this.curLang) {
            this.curLang = targetLang;
        }

        const loadedLanguages = this.loadedBundles[bundleName] || new Set<string>();
        if (loadedLanguages.has(targetLang)) {
            return;
        }

        const bundle = assetManager.bundles.get(bundleName);
        if (!bundle) {
            return;
        }

        const filePath = `Res/i18n/${targetLang}`;
        if (!bundle.getInfoWithPath(filePath)) {
            return;
        }

        const bundleLoading = this.loadingLanguages[bundleName] || new Map<string, Promise<void>>();
        this.loadingLanguages[bundleName] = bundleLoading;
        let loading = bundleLoading.get(targetLang);
        if (!loading) {
            loading = (async () => {
                try {
                    // 等待期间可能已经由其他调用完成，避免重复合并语言数据。
                    if (loadedLanguages.has(targetLang)) {
                        return;
                    }
                    const langAsset = await app.res.loadRes<JsonAsset>(`${bundleName}/${filePath}`);
                    this.langData[targetLang] = { ...this.langData[targetLang], ...langAsset.json };
                    loadedLanguages.add(targetLang);
                    this.loadedBundles[bundleName] = loadedLanguages;
                } finally {
                    bundleLoading.delete(targetLang);
                }
            })();
            bundleLoading.set(targetLang, loading);
        }
        await loading;
    }

    /**
     * 根据键获取语言对应的文本内容，支持模板参数插值与嵌套多语言键解析
     * - `{key}` 或 `{user.name}`：从 params 取值替换
     * - `{@key}`：从 params 取出语言键，再递归翻译为当前语言文本
     * @param key 文本键
     * @param params 可选模板参数对象
     * @param def 缺省兜底文本
     * @returns 语言对应的文本内容
     */
    getLanguage(key: string, params?: Record<string, any>, def: string = ""): string {
        const raw = this.langData[this.curLang]?.[key] ?? def;
        if (!params) {
            return raw;
        }
        return this.formatTemplate(raw, params);
    }

    /**
     * 格式化模板字符串，支持 `{path}` 取值与 `{@path}` 嵌套多语言翻译
     * @param template 模板文本
     * @param data 数据上下文
     */
    formatTemplate(template: string, data?: Record<string, any>): string {
        if (!template || !data) {
            return template;
        }
        return template.replace(/\{(@?)([\w.]+)\}/g, (match, isI18nKey: string, path: string) => {
            const val = this.resolvePath(data, path);
            if (val === undefined || val === null) {
                return match;
            }
            if (isI18nKey === "@") {
                const subKey = String(val);
                return this.getLanguage(subKey, undefined, subKey);
            }
            return String(val);
        });
    }

    private resolvePath(source: Record<string, any>, path: string): any {
        if (!source || !path) {
            return undefined;
        }
        if (Object.prototype.hasOwnProperty.call(source, path)) {
            return source[path];
        }
        const parts = path.split(".");
        let cur: any = source;
        for (const p of parts) {
            if (cur === null || cur === undefined || typeof cur !== "object") {
                return undefined;
            }
            cur = cur[p];
        }
        return cur;
    }
}
