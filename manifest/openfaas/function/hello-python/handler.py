def handle(req):
    """handle a request to the function
    Args:
        req (str): request body
    """

    response = f"Hello! You said: {req}"
    return response
