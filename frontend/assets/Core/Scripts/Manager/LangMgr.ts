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
    private langData: Record<string, Set<string>> = {};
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
    async loadLanguageData(bundleName: string, langCode: string = this.curLang) {
        const loadedLanguages = this.loadedBundles[bundleName] || new Set<string>();
        if (loadedLanguages.has(langCode)) {
            return;
        }

        const filePath = `/Res/Lang/Lable/${langCode}`;
        const bundle = assetManager.bundles.get(bundleName);
        if (!bundle || !bundle.getInfoWithPath(filePath)) {
            return;
        }

        const bundleLoading = this.loadingLanguages[bundleName] || new Map<string, Promise<void>>();
        this.loadingLanguages[bundleName] = bundleLoading;
        let loading = bundleLoading.get(langCode);
        if (!loading) {
            loading = (async () => {
                try {
                    // 等待期间可能已经由其他调用完成，避免重复合并语言数据。
                    if (loadedLanguages.has(langCode)) {
                        return;
                    }
                    const langAsset = await app.res.loadRes<JsonAsset>(`${bundleName}` + filePath);
                    this.langData[langCode] = { ...this.langData[langCode], ...langAsset.json };
                    loadedLanguages.add(langCode);
                    this.loadedBundles[bundleName] = loadedLanguages;
                } finally {
                    bundleLoading.delete(langCode);
                }
            })();
            bundleLoading.set(langCode, loading);
        }
        await loading;
    }

    /**
     * 根据键获取语言对应的文本内容
     * @param key 文本键
     * @param def 默认显示内容
     * @returns 语言对应的文本内容
     */
    getLanguage(key: string, def: string = "") {
        return this.langData[this.curLang]?.[key] ?? def;
    }
}
