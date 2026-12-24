class_name O4Sound
extends RefCounted
## Разовый звук в точке: играет и сам удаляется.

static func at(node: Node3D, stream: AudioStream, size := 4.0, volume := 0.0, pitch := 1.0) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.unit_size = size
	voice.volume_db = volume
	voice.pitch_scale = pitch
	voice.max_distance = 60.0
	node.add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
	return voice
