import { webSocketServer } from "..";
import { RoomModel, RoomStatus, UserModel } from "../shared/global/data";
import { hall } from "./Hall";
import { User } from "./User";

export class Room implements RoomModel {

    constructor(_roomId: string) {
        this.roomId = _roomId;
    }

    peopleNum: number = 2;
    resultReward: number = -1;
    roomId: string;
    users: Record<string, User> = Object.create(null);
    roomStatus: RoomStatus = RoomStatus.GAME_WAIT;
    round: number = 0;
    lastUserId: string = "";
    currentUserId: string = "";

    /**
     * 添加玩家到房间
     * @param user 用户对象
    */
    addUser(user: User) {
        // 补位时复用空座，先手由座位决定，与加入顺序无关。
        const occupied = new Set(Object.values(this.users).map(player => player.pos));
        user.pos = 0;
        while (occupied.has(user.pos)) user.pos++;
        user.selectIdx = -1;
        user.changeScore = 0;
        this.users[user.userId] = user;

        if (occupied.size + 1 === this.peopleNum) {
            const first = Object.values(this.users).find(player => player.pos === 0)!;
            this.lastUserId = this.currentUserId = first.userId;
            this.resultReward = Math.floor(Math.random() * 2);
            this.roomStatus = RoomStatus.GAME_START;
        }

        webSocketServer.broadcastMsg("RoomUpdate", { roomInfo: this.getRoomData() }, hall.getUserToConn(this.users));
    }

    /**
     * 从房间中删除玩家
     * @param userId 用户ID
    */
    delUser(userId: string) {
        if (!this.hasUser(userId)) return;
        delete this.users[userId];
        // 退出和断线共用此路径。未完成的对局作废，已结算的房间不重新开放。
        if (this.roomStatus === RoomStatus.GAME_START) {
            this.roomStatus = RoomStatus.GAME_WAIT;
            this.currentUserId = this.lastUserId = "";
            this.round = 0;
            this.resultReward = -1;
            for (const player of Object.values(this.users)) {
                player.selectIdx = -1;
                player.changeScore = 0;
            }
        }
        hall.onPlayerExit?.(userId, this.roomId);

        webSocketServer.broadcastMsg("RoomUpdate", { roomInfo: this.getRoomData() }, hall.getUserToConn(this.users));
    }

    /**
     * 清空房间内所有玩家
    */
    clearUser() {
        for (const user of Object.values(this.users)) {
            this.delUser(user.userId);
        }
    }

    /**
     * 获取下一个操作的用户ID
     * @returns 下一个操作的用户ID，如果没有找到则返回空字符串
     */
    nextUserId(): string {
        // 获取当前操作的用户
        const currentUser = this.users[this.currentUserId];
        if (!currentUser) {
            return "";
        }

        // 获取当前用户的位置
        const currentPos = currentUser.pos;
        // 获取所有用户的位置并排序
        const userPositions = Object.values(this.users).map(user => user.pos).sort((a, b) => a - b);

        // 获取下一个用户的位置索引
        let nextPosIndex = userPositions.indexOf(currentPos) + 1;
        if (nextPosIndex >= userPositions.length) {
            nextPosIndex = 0;
        }

        // 获取下一个用户的位置
        const nextPos = userPositions[nextPosIndex];
        // 查找并返回下一个用户的ID
        for (const user of Object.values(this.users)) {
            if (user.pos === nextPos) {
                return user.userId;
            }
        }

        return "";
    }

    /**
     * 检查房间中是否存在指定用户
     * @param userId 用户ID
     * @returns 如果用户存在，返回用户对象；否则返回undefined
     */
    hasUser(userId: string) {
        return this.users[userId];
    }

    /**
     * 根据连接ID检查玩家是否在此房间内
     * @param connId 连接ID
     * @returns 如果玩家存在，返回用户对象；否则返回undefined
     */
    hasUserByConnId(connId: string) {
        for (const user of Object.values(this.users)) {
            if (user.conn?.id == connId) {
                return user;
            }
        }
        return;
    }

    /**
     * 获取房间的详细数据
     * @returns 返回房间的RoomModel对象
     */
    getRoomData(): RoomModel {
        // 广播只传公开字段，避免携带连接对象、会话和本轮答案。
        const users: Record<string, UserModel> = Object.create(null);
        for (const { userId, userName, headImg, pos, selectIdx, score, changeScore, gold } of Object.values(this.users)) {
            users[userId] = { userId, userName, headImg, pos, selectIdx, score, changeScore, gold, token: "" };
        }
        const { roomId, roomStatus, round, lastUserId, currentUserId, peopleNum } = this;
        return { roomId, roomStatus, round, lastUserId, currentUserId, peopleNum, users };
    }

}
