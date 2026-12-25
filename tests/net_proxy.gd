class_name NetProxy
extends Node
## Stands between a guest and a host on real sockets and makes the line bad in both ways.

var toward_host: NetLine
var toward_guest: NetLine
## Nothing gets through while true, as when the Wi-Fi drops.
var cut: bool = false

var _front: PacketPeerUDP = PacketPeerUDP.new()
var _back: PacketPeerUDP = PacketPeerUDP.new()
var _guest_ip: String = ""
var _guest_port: int = 0


func open(port: int, host_port: int, delay: float, jitter: float, loss: float) -> void:
	toward_host = NetLine.new(delay, jitter, loss, 11)
	toward_guest = NetLine.new(delay, jitter, loss, 12)
	_front.bind(port, "127.0.0.1")
	_back.connect_to_host("127.0.0.1", host_port)


func _process(_delta: float) -> void:
	var now: float = Time.get_ticks_msec()
	while _front.get_available_packet_count() > 0:
		var data: PackedByteArray = _front.get_packet()
		_guest_ip = _front.get_packet_ip()
		_guest_port = _front.get_packet_port()
		if not cut:
			toward_host.send(now, data)
	while _back.get_available_packet_count() > 0:
		var data: PackedByteArray = _back.get_packet()
		if not cut:
			toward_guest.send(now, data)
	for data: PackedByteArray in toward_host.arrived(now):
		_back.put_packet(data)
	if _guest_ip != "":
		_front.set_dest_address(_guest_ip, _guest_port)
		for data: PackedByteArray in toward_guest.arrived(now):
			_front.put_packet(data)


func _exit_tree() -> void:
	_front.close()
	_back.close()
