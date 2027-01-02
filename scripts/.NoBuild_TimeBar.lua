--这是我自己用的 this is only used to myself
function onDestroy()
	setPropertyFromClass(
		'backend.ClientPrefs',
		'data.timeBarType',
		'Time Left'
	)
	setPropertyFromClass('backend.ClientPrefs', 'data.scoreZoom', true)
end