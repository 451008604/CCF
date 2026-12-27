import { ApiCall } from "tsrpc";
import { ReqRoomList, ResRoomList } from "../shared/protocols/PtlRoomList";
import { hall } from "../models/Hall";

export default async function (call: ApiCall<ReqRoomList, ResRoomList>) {
    const rooms = hall.getWaitingRooms().map(room => room.getRoomData());
    call.succ({ roomList: rooms });
}
