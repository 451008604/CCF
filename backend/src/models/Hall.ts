import { Room } from "./Room";
import { WsConnection } from "tsrpc";
import { RoomStatus } from "../shared/global/data";
import { User } from "./User";
import { webSocketServer } from "..";

class Hall {

    rooms: Map<string, Room> = new Map();
    onPlayerExit?: (userId: string, roomId: string) => void;

    // 只有房号不存在时才能建房，满员或已结束的房间不能被同名覆盖。
    joinRoom(roomId: string, user: User, peopleNum: number): { ok: true } | { ok: false; message: string } {
        const existing = this.userRoomByConnId(user.conn.id);
        if (existing) {
            if ((roomId && existing.room.roomId !== roomId) || existing.user.userId !== user.userId) {
                return { ok: false, message: "请先退出当前房间" };
            }
            // 同一连接重试只补发快照，不能重置座位和本局分数。
            webSocketServer.broadcastMsg("RoomUpdate", { roomInfo: existing.room.getRoomData() }, [user.conn]);
            return { ok: true };
        }
        if (this.userExistRoomByUserToken(user.userId)) {
            return { ok: false, message: "该玩家已在房间中" };
        }

        // 保留空房号自动建房的约定，同一毫秒的请求也要分配不同房号。
        if (!roomId) {
            let id = Date.now();
            while (this.rooms.has(String(id))) id++;
            roomId = String(id);
        }
        let room = this.rooms.get(roomId);
        if (!room) {
            room = new Room(roomId);
            room.peopleNum = peopleNum;
            this.rooms.set(roomId, room);
        } else if (room.roomStatus !== RoomStatus.GAME_WAIT || Object.keys(room.users).length >= room.peopleNum) {
            return { ok: false, message: "房间已满或已结束" };
        }
        room.addUser(user);
        return { ok: true };
    }

    /**
     * 删除房间
     * @param roomId 房间ID
     */
    deleteRoom(roomId: string) {
        let room = this.rooms.get(roomId);
        if (!room) {
            return;
        }
        // 清空所有玩家
        room.clearUser();
        // 删除房间
        this.rooms.delete(roomId);
    }

    /**
     * 根据连接Id获取玩家所在房间
     * @param connId 连接ID
     * @returns 包含房间和用户对象的对象
     */
    userRoomByConnId(connId: string) {
        for (const room of this.rooms.values()) {
            let user = room.hasUserByConnId(connId);
            if (user) {
                return { room, user };
            }
        }
    }

    /**
     * 根据连接ID退出玩家所在的房间。
     * @param connId 连接ID
     */
    userQuitRoomByConnId(connId: string) {
        let info = this.userRoomByConnId(connId);
        if (info) {
            info.room.delUser(info.user.userId);
            if (Object.values(info.room.users).length == 0) {
                this.deleteRoom(info.room.roomId);
            }
        }
    }

    /**
     * 根据用户的ID获取玩家所在的房间。
     * @param userId 用户的ID
     * @returns 如果找到，返回房间对象；否则返回undefined。
     */
    userExistRoomByUserToken(userId: string) {
        for (const room of this.rooms.values()) {
            if (room.hasUser(userId)) {
                return room;
            }
        }
        return;
    }

    /**
     * 获取所有处于等待状态的房间。
     * @returns 返回一个包含所有等待中房间的数组。
     */
    getWaitingRooms() {
        let rooms: Room[] = [];
        for (const room of this.rooms.values()) {
            if (room.roomStatus == RoomStatus.GAME_WAIT) {
                rooms.push(room);
            }
        }
        return rooms;
    }

    /**
     * 获取用户的连接对象。
     * @param users 用户的Map集合
     * @returns 返回一个包含所有用户连接的数组。
     */
    getUserToConn(users: { [key: string]: User; }) {
        let conns: WsConnection[] = [];
        for (const user of Object.values(users)) {
            for (const conn of webSocketServer.connections.values()) {
                if (conn.id == user.conn?.id) {
                    conns.push(conn);
                    break;
                }
            }
        }
        return conns;
    }
}

export var hall = new Hall();
