jQuery ->
  admin_is_super_user_check()

admin_is_super_user_check = ->
  $.ajax "/admin_user/role",
    type: 'GET',
    dataType: 'html',
    error: (jqXHR, textStatus, errorThrown) ->
      console.log("AJAX Error: #{textStatus}")
      return false
    success: (status, textStatus, jqXHR) ->
      if localStorage.getItem("another_reload") == "true"
        localStorage.removeItem("another_reload")
        location.reload()

      console.log("GET ROLE!")
      if JSON.parse(status)["user_role"] == 'super'
        do_checkbox_with_state()

do_checkbox_with_state = ->
  $.ajax "/admin_user/fast_load_status",
    type: 'GET',
    dataType: 'html',
    error: (jqXHR, textStatus, errorThrown) ->
      console.log("AJAX Error: #{textStatus}")
      return false
    success: (status, textStatus, jqXHR) ->
      if localStorage.getItem("another_reload") == "true"
        localStorage.removeItem("another_reload")
        location.reload()

      if JSON.parse(status)['fast_load_status']
        $("#tabs").append('<li><label style="color: #cdcdcd;">Toggle Fast load</label> <input type="checkbox" checked id="fast_load" style="vertical-align: middle;"></input></li>')
      else
        $("#tabs").append('<li><label style="color: #cdcdcd;">Toggle Fast load</label> <input type="checkbox" id="fast_load" style="vertical-align: middle;"></input></li>')

      $("#fast_load").click ->
        toggle_fast_load_field()

toggle_fast_load_field = ->
  console.log("On fast_load click!")
  # this just triggers toggle of rails session fast_load value
  $.ajax "/admin_user/toggle_fast_load",
    type: 'POST',
    dataType: 'html',
    error: (jqXHR, textStatus, errorThrown) ->
      console.log("AJAX Error: #{textStatus}")
      return false
    success: (status, textStatus, jqXHR) ->
      localStorage.setItem("another_reload", "true")
      location.reload()




