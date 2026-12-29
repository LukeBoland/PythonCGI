// Shared by the management pages: icon in the top bar, logout link, and back to login when the session ends.
$(document).ajaxError(function(event, xhr) {
    if (xhr.status == 401) {
        window.location.href = "cgi-bin/login.py";
    }
});
function escapeHtml(text) {
    return $("<i>").text(text).html().replace(/"/g, "&quot;").replace(/'/g, "&#39;");
}
$(document).ready(function() {
    // The smaller margin makes up for the icon's width, so the tabs stay in place
    $(".header h2").css("margin-right", "117px")
        .prepend("<img src='favicon.svg' alt='' width='30' height='30' style='vertical-align: middle; margin-right: 8px;'>");
    $("<li><a href='#'>Log out</a></li>").appendTo(".nav").on("click", function() {
        $.post("cgi-bin/login.py", { logout: 1 }, function() {
            window.location.href = "cgi-bin/login.py";
        });
        return false;
    });
});
