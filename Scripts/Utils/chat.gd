@icon("res://addons/at-icons/control/dialogue.svg")
class_name Chat
extends Control

@onready var chat_label := %RichTextLabel
@onready var chat_input := %LineEdit
@onready var chat_fold := %Chat
@onready var auto_hide_timer := %Timer

@export var auto_hide := true

const EMOJI_MAP := {
	# Happy / Smile
	":smile:": "[img=42]res://Resources/Emojis/smile.tres[/img]",
	":happy:": "[img=42]res://Resources/Emojis/smile.tres[/img]",
	":slight_smile:": "[img=42]res://Resources/Emojis/smile.tres[/img]",
	":)": "[img=42]res://Resources/Emojis/smile.tres[/img]",
	":-)": "[img=42]res://Resources/Emojis/smile.tres[/img]",
	
	# Grin / Laugh / Joy
	":grin:": "[img=42]res://Resources/Emojis/grin.tres[/img]",
	":D": "[img=42]res://Resources/Emojis/grin.tres[/img]",
	":-D": "[img=42]res://Resources/Emojis/grin.tres[/img]",
	":laughing:": "[img=42]res://Resources/Emojis/laughing.tres[/img]",
	":lol:": "[img=42]res://Resources/Emojis/laughing.tres[/img]",
	":xD": "[img=42]res://Resources/Emojis/laughing.tres[/img]",
	":XD": "[img=42]res://Resources/Emojis/laughing.tres[/img]",
	":joy:": "[img=42]res://Resources/Emojis/joy.tres[/img]",
	":rofl:": "[img=42]res://Resources/Emojis/joy.tres[/img]",
	":sweat_smile:": "[img=42]res://Resources/Emojis/sweat_smile.tres[/img]",
	":sweat:": "[img=42]res://Resources/Emojis/sweat.tres[/img]",

	# Sad / Crying
	":sad:": "[img=42]res://Resources/Emojis/sad.tres[/img]",
	":(": "[img=42]res://Resources/Emojis/sad.tres[/img]",
	":-(": "[img=42]res://Resources/Emojis/sad.tres[/img]",
	":cry:": "[img=42]res://Resources/Emojis/cry.tres[/img]",
	":'(": "[img=42]res://Resources/Emojis/cry.tres[/img]",
	":sob:": "[img=42]res://Resources/Emojis/sob.tres[/img]",
	":bawling:": "[img=42]res://Resources/Emojis/sob.tres[/img]",

	# Angry / Imp
	":angry:": "[img=42]res://Resources/Emojis/angry.tres[/img]",
	">:(": "[img=42]res://Resources/Emojis/angry.tres[/img]",
	":mad:": "[img=42]res://Resources/Emojis/angry.tres[/img]",
	":imp:": "[img=42]res://Resources/Emojis/imp.tres[/img]",
	":devil:": "[img=42]res://Resources/Emojis/imp.tres[/img]",

	# Confused / Question / Expressions
	":?:": "[img=42]res://Resources/Emojis/confused.tres[/img]",
	":confused:": "[img=42]res://Resources/Emojis/confused.tres[/img]",
	":huh:": "[img=42]res://Resources/Emojis/confused.tres[/img]",
	":cool:": "[img=42]res://Resources/Emojis/cool.tres[/img]",
	"B-)": "[img=42]res://Resources/Emojis/cool.tres[/img]",
	":derp:": "[img=42]res://Resources/Emojis/derp.tres[/img]",
	":no_mouth:": "[img=42]res://Resources/Emojis/no_mouth.tres[/img]",
	":mute:": "[img=42]res://Resources/Emojis/no_mouth.tres[/img]",
	":scared:": "[img=42]res://Resources/Emojis/scared.tres[/img]",
	":shocked:": "[img=42]res://Resources/Emojis/scared.tres[/img]",
	":upside_down:": "[img=42]res://Resources/Emojis/upside_down.tres[/img]",
	":yum:": "[img=42]res://Resources/Emojis/yum.tres[/img]",
	":tasty:": "[img=42]res://Resources/Emojis/yum.tres[/img]",
	":died:": "[img=42]res://Resources/Emojis/died.tres[/img]",
	":skull:": "[img=42]res://Resources/Emojis/skull.tres[/img]",
	":dead:": "[img=42]res://Resources/Emojis/died.tres[/img]",

	# Love / Hearts
	":heart_eyes:": "[img=42]res://Resources/Emojis/heart_eyes.tres[/img]",
	":love:": "[img=42]res://Resources/Emojis/love.tres[/img]",
	":heart:": "[img=42]res://Resources/Emojis/heart.tres[/img]",
	"<3": "[img=42]res://Resources/Emojis/heart.tres[/img]",
	":hearts:": "[img=42]res://Resources/Emojis/hearts.tres[/img]",

	# Reaction & Status
	":nerd:": "[img=42]res://Resources/Emojis/nerd.tres[/img]",
	":geek:": "[img=42]res://Resources/Emojis/nerd.tres[/img]",
	":check:": "[img=42]res://Resources/Emojis/check.tres[/img]",
	":yes:": "[img=42]res://Resources/Emojis/check.tres[/img]",
	":x:": "[img=42]res://Resources/Emojis/x.tres[/img]",
	":no:": "[img=42]res://Resources/Emojis/x.tres[/img]",
	"!": "[img=42]res://Resources/Emojis/!.tres[/img]",
	"?": "[img=42]res://Resources/Emojis/?.tres[/img]",
	":music:": "[img=42]res://Resources/Emojis/music.tres[/img]",
	":note:": "[img=42]res://Resources/Emojis/music.tres[/img]",
	":zzz:": "[img=42]res://Resources/Emojis/zzz.tres[/img]",
	":sleep:": "[img=42]res://Resources/Emojis/zzz.tres[/img]",
	":star:": "[img=42]res://Resources/Emojis/star.tres[/img]",
	":stars:": "[img=42]res://Resources/Emojis/stars.tres[/img]",
	":coin:": "[img=42]res://Resources/Emojis/coin.tres[/img]",
	":gold:": "[img=42]res://Resources/Emojis/coin.tres[/img]",
	":$:": "[img=42]res://Resources/Emojis/$.tres[/img]",
	":money:": "[img=42]res://Resources/Emojis/$.tres[/img]",

	# Hands & Custom
	":thumbs_up:": "[img=42]res://Resources/Emojis/thumbs_up.tres[/img]",
	":+1:": "[img=42]res://Resources/Emojis/thumbs_up.tres[/img]",
	":like:": "[img=42]res://Resources/Emojis/thumbs_up.tres[/img]",
	":thumbs_down:": "[img=42]res://Resources/Emojis/thumbs_down.tres[/img]",
	":-1:": "[img=42]res://Resources/Emojis/thumbs_down.tres[/img]",
	":dislike:": "[img=42]res://Resources/Emojis/thumbs_down.tres[/img]",
	":paws_up:": "[img=42]res://Resources/Emojis/paws_up.tres[/img]",
	":paws_down:": "[img=42]res://Resources/Emojis/paws_down.tres[/img]",
	":nooble:": "[img=42]res://Resources/Emojis/nooble.tres[/img]",
}

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if auto_hide:
		chat_fold.fold()
		auto_hide_timer.connect("timeout", _on_timer_timeout)
	else:
		chat_fold.expand()
	
	NetworkHandler.new_message_recieved.connect(_on_new_message_recieved)
	chat_input.connect("text_submitted", _on_text_submitted)
	


func _on_new_message_recieved() -> void:
	chat_fold.expand()
	chat_label.text = NetworkHandler.chat_history
	if auto_hide:
		auto_hide_timer.start()

func _on_text_submitted(msg: String) -> void:
	var formatted_msg := parse_emojis(msg)
	NetworkHandler.send_message.rpc(formatted_msg, NetworkHandler.local_username)
	chat_input.clear()

func _on_timer_timeout() -> void:
	chat_fold.fold()

func parse_emojis(text: String) -> String:
	var parsed_text := text
	for shortcut in EMOJI_MAP.keys():
		if shortcut in parsed_text:
			parsed_text = parsed_text.replace(shortcut, EMOJI_MAP[shortcut])
	return parsed_text

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("Open Chat"):
		chat_fold.expand()
		chat_input.grab_focus()
