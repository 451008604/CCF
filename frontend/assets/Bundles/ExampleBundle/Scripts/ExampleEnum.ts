/**
 * 示例模块的业务事件ID。
 * 注意：框架保留段从 0x100001 开始（见 FrameEnumEventMsgID），业务事件ID请避开该区间。
 */
export enum ExampleMsgId {
    /** 弹窗创建了一条新数据，参数：名称(string) */
    ItemCreated = 0x200001,
}
