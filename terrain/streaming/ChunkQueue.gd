class_name ChunkQueue
extends Object

var _queue: Array = []

func enqueue(job):
    _queue.append(job)

func dequeue():
    if _queue.size() == 0:
        return null
    return _queue.pop_front()

func is_empty() -> bool:
    return _queue.size() == 0
