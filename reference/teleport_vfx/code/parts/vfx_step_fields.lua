	-- (teleport) fields not refreshed last frame stop emitting; their column fades, their particles finish, then
	-- the part pools
	for key, field in self._fields do
		if field.Frame < self._frame - 1 then
			self._fields[key] = nil
			stopField(field)
			table.insert(self._fading, field)
		else
			breatheField(self, field)
		end
	end
	local fadeIndex = 1
	while fadeIndex <= #self._fading do
		local field = self._fading[fadeIndex]
		field.Age += step
		local column = fieldPreset(field.Preset).Column
		local fade = math.clamp(field.Age / column.FadeTime, 0, 1)
		for index, beam in field.Beams do
			if fade >= 1 then
				beam.Enabled = false
			else
				beam.Transparency = fadedSequence(column.Beams[index].Transparency, fade)
			end
		end
		if field.Age >= field.Hold then
			local last = #self._fading
			self._fading[fadeIndex] = self._fading[last]
			self._fading[last] = nil
			poolField(self, field)
		else
			fadeIndex += 1
		end
	end
