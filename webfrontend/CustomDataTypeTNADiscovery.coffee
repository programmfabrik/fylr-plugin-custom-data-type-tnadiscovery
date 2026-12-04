class CustomDataTypeTNADiscovery extends CustomDataTypeWithCommonsAsPlugin

  #######################################################################
  # return the prefix for localization for this data type.
  # Note: This function is supposed to be deprecated, but is still used 
  # internally and has to be used here as a workaround because the 
  # default generates tna.discovery
  getL10NPrefix: ->
    'custom.data.type.tnadiscovery'

  #######################################################################
  # return name of plugin
  getCustomDataTypeName: ->
    "custom:base.custom-data-type-tnadiscovery.tnadiscovery"


  #######################################################################
  # return name (l10n) of plugin
  getCustomDataTypeNameLocalized: ->
    $$("custom.data.type.tnadiscovery.name")

  #######################################################################
  # support geostandard in frontend?
  supportsGeoStandard: ->
    return false
    

  #######################################################################
  # configure used facet
  getFacet: (opts) ->
    opts.field = @
    new CustomDataTypeTNADiscoveryFacet(opts)

  #######################################################################
  # get frontend-language
  getFrontendLanguage: () ->
    # language
    desiredLanguage = ez5?.loca?.getLanguage()
    if desiredLanguage
      desiredLanguage = desiredLanguage.split('-')
      desiredLanguage = desiredLanguage[0]
    else
      desiredLanguage = false

    desiredLanguage


  #######################################################################
  # route a Discovery API request through the plugin's proxy endpoint (the API sends no CORS headers)
  __proxyURL: (url) ->
    ez5.getAbsoluteURL('api/v1/plugin/extension/custom-data-type-tnadiscovery/proxy?url=' + encodeURIComponent(url) + '&access_token=' + ez5.session.token)

   
  #######################################################################
  # get more info about record
  __getAdditionalTooltipInfo: (uri, tooltip, extendedInfo_xhr) ->    
    uri = decodeURIComponent(uri)
    uri = uri.replace('http://discovery.nationalarchives.gov.uk/details/r/', '')

    # abort eventually running request
    if extendedInfo_xhr.xhr != undefined
      extendedInfo_xhr.xhr.abort()

    # start new request to tnadiscovery-API
    # http://C3218935
    extendedInfo_xhr.xhr = new (CUI.XHR)(url: @__proxyURL('https://discovery.nationalarchives.gov.uk/API/records/v1/details/' + uri))
    extendedInfo_xhr.xhr.start()
    .done((data, status, statusText) ->
      htmlContent = ''
      for own key, value of data
        if value != null && value != 'null' && value != 0 && value != '0' && value != ''
          if typeof value is 'string'
            htmlContent = htmlContent + '<b>' + key + ': </b>' + value + '<br /><br />'
          if typeof value is 'object'
            if value.length == undefined
              htmlContent = htmlContent + '<b>' + key + ': </b><br />'
              for own key2, value2 of value
                if typeof value2 is 'string'
                  value2 = value2.replace(/<\/?[^>]+(>|$)/g, "");
                  htmlContent = htmlContent + '<u>' + key2 + ': </u>' + value2 + '<br />'
              htmlContent = htmlContent + '<br />'
      htmlContent = '<div style="padding: 8px;">' + htmlContent + '</div>'
      tooltip.DOM.innerHTML = htmlContent
      tooltip.autoSize()
    )

    return


  #######################################################################
  # handle suggestions-menu  (POPOVER)
  #######################################################################
  __updateSuggestionsMenu: (cdata, cdata_form, searchstring, input, suggest_Menu, searchsuggest_xhr, layout, opts) ->
    that = @

    delayMillisseconds = 200

    setTimeout ( ->

        tnadiscovery_searchstring = searchstring
        tnadiscovery_countSuggestions = 20

        if (cdata_form)
          tnadiscovery_searchstring = cdata_form.getFieldsByName("searchbarInput")[0].getValue()
          tnadiscovery_countSuggestions = cdata_form.getFieldsByName("countOfSuggestions")[0].getValue()

        tnadiscovery_searchstring = '"' + encodeURIComponent(tnadiscovery_searchstring) + '"'

        if tnadiscovery_searchstring.length < 2
            return

        # run autocomplete-search via xhr
        if searchsuggest_xhr.xhr != undefined
            # abort eventually running request
            searchsuggest_xhr.xhr.abort()

        # start new request
        url = 'https://discovery.nationalarchives.gov.uk/API/search/v1/records?sps.searchQuery=' + tnadiscovery_searchstring + '&sps.sortByOption=RELEVANCE&sps.resultsPageSize=' + tnadiscovery_countSuggestions
        searchsuggest_xhr.xhr = new (CUI.XHR)(url: that.__proxyURL(url))
        searchsuggest_xhr.xhr.start().done((data, status, statusText) ->

            extendedInfo_xhr = { "xhr" : undefined }

            # create new menu with suggestions
            menu_items = []
            # the actual Featureclass
            for suggestion, key in data.records
              jsonValue = {}
              jsonValue.discoveryID = suggestion.id
              jsonValue.discoveryURL = 'http://discovery.nationalarchives.gov.uk/details/r/' + suggestion.id
              jsonValue.referenceNumber = suggestion.reference
              jsonValue.locationHeld = suggestion.heldBy[0]
              jsonValue.title = suggestion.title
              jsonValue.description = suggestion.description
              jsonStrValue = JSON.stringify(jsonValue)

              listStr = suggestion.reference + ': ' + suggestion.title
              if listStr.length > 55
                listStr = listStr.substring(0,55)+' ...';

              do(key) ->
                suggestionId = suggestion.id
                item =
                  text: listStr
                  value: jsonStrValue
                  tooltip:
                    markdown: true
                    placement: "e"
                    content: (tooltip) ->
                      that.__getAdditionalTooltipInfo(suggestionId, tooltip, extendedInfo_xhr)
                      new CUI.Label(icon: "spinner", text: $$('custom.data.type.tnadiscovery.modal.form.text.loading'))
                menu_items.push item

            # set new items to menu
            itemList =
              onClick: (ev2, btn) ->

                # lock in save data
                jsonStrValue = btn.getOpt("value")
                jsonValue = JSON.parse(jsonStrValue);

                cdata.discoveryID = jsonValue.discoveryID
                cdata.discoveryURL = jsonValue.discoveryURL
                cdata.referenceNumber = jsonValue.referenceNumber
                cdata.locationHeld = jsonValue.locationHeld
                cdata.title = jsonValue.title
                cdata.description = jsonValue.description
                cdata.conceptName = jsonValue.referenceNumber
                cdata.conceptURI = jsonValue.discoveryURL

                # _standard & _fulltext
                cdata._fulltext = TNADiscoveryUtil.getFullTextFromTNADiscoveryJSON jsonValue, false
                cdata._standard = TNADiscoveryUtil.getStandardFromTNADiscoveryJSON that, jsonValue, cdata, false

                # update the layout in form
                that.__updateResult(cdata, layout, opts)
                # hide suggest-menu
                suggest_Menu.hide()
                # close popover
                if that.popover
                  that.popover.hide()
              items: menu_items

            # if no hits set "empty" message to menu
            ###
            if itemList.items.length == 0
              itemList =
                items: [
                  text: " --- "
                  value: undefined
            ###
            suggest_Menu.setItemList(itemList)
            suggest_Menu.show()

        )
    ), delayMillisseconds


  #######################################################################
  # create form
  __getEditorFields: (cdata) ->
    countSelect = {
      type: CUI.Select
      undo_and_changed_support: false
      class: 'commonPlugin_Select'
      form:
          label: $$('custom.data.type.tnadiscovery.modal.form.text.count')
      options: [
        (
            value: 10
            text: '10 Vorschläge'
        )
        (
            value: 20
            text: '20 Vorschläge'
        )
        (
            value: 50
            text: '50 Vorschläge'
        )
        (
            value: 100
            text: '100 Vorschläge'
        )
      ]
      name: 'countOfSuggestions'
    }

    searchInput = {
      type: CUI.Input
      undo_and_changed_support: false
      form:
        label: $$("custom.data.type.tnadiscovery.modal.form.text.searchbar")
      placeholder: $$("custom.data.type.tnadiscovery.modal.form.text.searchbar.placeholder")
      name: "searchbarInput"
      class: 'commonPlugin_Input'
    }
    
    fields = []
    fields.push countSelect
    fields.push searchInput

    fields

  #######################################################################
  # renders the "result" in original form (outside popover)
  __renderButtonByData: (cdata) ->

    that = @
    # when status is empty or invalid --> message

    switch @getDataStatus(cdata)
      when "empty"
        return new CUI.EmptyLabel(text: $$("custom.data.type.tnadiscovery.edit.no_tnadiscovery")).DOM
      when "invalid"
        return new CUI.EmptyLabel(text: $$("custom.data.type.tnadiscovery.edit.no_valid_tnadiscovery")).DOM

    # output Result of picked tnadiscovery-Entry

    list = new CUI.VerticalList
      maximize: false
      content: [
        new CUI.Label
          text: " "
        new CUI.ButtonHref
          name: "outputButtonHref"
          href: cdata.discoveryURL
          target: "_blank"
          icon_left: new CUI.Icon(class: "fa-external-link")
          text: cdata.discoveryURL
        new CUI.Label
          text: cdata.title
          multiline: true
          manage_overflow: true
        new CUI.Label
          text: '[' + cdata.referenceNumber + ']'
          multiline: true
          manage_overflow: true
        new CUI.Label
          text: cdata.description
          multiline: true
          manage_overflow: true
        new CUI.Label
          text: '[' + cdata.locationHeld + ']'
          multiline: true
          manage_overflow: true
      ]

    list.DOM

  #######################################################################
  # is called, when record is being saved by user
  getSaveData: (data, save_data, opts) ->
    if opts.demo_data
      # return demo data here
      return {
          conceptName : 'conceptName'
          conceptURI : 'conceptURI'
          discoveryID : 'discoveryID'
          discoveryURL : 'http://discoveryURL.tna.org'
          referenceNumber : '123123123'
          locationHeld : 'locationHeld'
          title : 'title title title title'
          description : 'description description description description description description description description description description description description'
      }

    cdata = data[@name()] or data._template?[@name()]

    switch @getDataStatus(cdata)
      when "invalid"
        throw InvalidSaveDataException

      when "empty"
        save_data[@name()] = null

      when "ok"
        save_data[@name()] =
          conceptName : cdata.referenceNumber.trim()
          conceptURI : cdata.discoveryURL.trim()
          discoveryID : cdata.discoveryID.trim()
          discoveryURL : cdata.discoveryURL.trim()
          referenceNumber : cdata.referenceNumber.trim()
          locationHeld : cdata.locationHeld.trim()
          title : cdata.title.trim()
          description : cdata.description.trim()
          _fulltext: TNADiscoveryUtil.getFullTextFromTNADiscoveryJSON cdata, false
          _standard: TNADiscoveryUtil.getStandardFromTNADiscoveryJSON @, cdata, cdata, false


  #######################################################################
  # checks the form and returns status
  getDataStatus: (cdata) ->
    if (cdata)
        if cdata.referenceNumber and cdata.title

          if cdata.referenceNumber != '' and cdata.title != ''
            return "ok"
          else
            return "empty"

        else
          cdata = {
                  conceptName : ''
                  conceptURI : ''
                  discoveryID : ''
                  discoveryURL : ''
                  referenceNumber : ''
                  locationHeld : ''
                  title : ''
                  description : ''
            }
          return "empty"
    else
      cdata = {
            conceptName : ''
            conceptURI : ''
            discoveryID : ''
            discoveryURL : ''
            referenceNumber : ''
            locationHeld : ''
            title : ''
            description : ''
        }
      return "empty"


  #######################################################################
  # update result in Masterform
  __updateResult: (cdata, layout, opts) ->
    that = @
    # if field is not empty
    if cdata?.conceptURI
      # die uuid einkürzen..
      displayURI = cdata.conceptURI
      displayURI = displayURI.replace('http://', '')
      displayURI = displayURI.replace('https://', '')
      uriParts = displayURI.split('/')
      uuid = uriParts.pop()
      if uuid.length > 10
        uuid = uuid.substring(0,5) + '…'
        uriParts.push(uuid)
        displayURI = uriParts.join('/')

      info = new CUI.VerticalLayout
        class: 'ez5-info_commonPlugin'
        top:
          content:
            [
              new CUI.Label
                text: '[' + cdata.referenceNumber + ']'
                multiline: true
                manage_overflow: true
              new CUI.Label
                text: cdata.title
                multiline: true
                manage_overflow: true
              new CUI.Label
                text: cdata.description
                multiline: true
                manage_overflow: true
              new CUI.Label
                text: '[' + cdata.locationHeld + ']'
                multiline: true
                manage_overflow: true
            ]
        bottom:
          content:
            new CUI.Button
              name: "outputButtonHref"
              appearance: "flat"
              size: "normal"
              text: displayURI
              tooltip:
                markdown: true
                placement: 'nw'
                content: (tooltip) ->
                  # get jskos-details-data
                  encodedURI = encodeURIComponent(cdata.conceptURI)
                  extendedInfo_xhr = { "xhr" : undefined }
                  that.__getAdditionalTooltipInfo(encodedURI, tooltip, extendedInfo_xhr)
                  # loader, until details are xhred
                  new CUI.Label(icon: "spinner", text: $$('custom.data.type.dante.modal.form.popup.loadingstring'))
              onClick: (evt,button) =>
                  window.open cdata.conceptURI, "_blank"

      layout.replace(info, 'center')
      layout.addClass('ez5-linked-object-edit')
      options =
        class: 'ez5-linked-object-container'
      layout.__initPane(options, 'center')
    if ! cdata?.conceptURI
      suggest_Menu_directInput

      inputX = new CUI.Input
                  class: "pluginDirectSelectEditInput"
                  undo_and_changed_support: false
                  name: "directSelectInput"
                  content_size: false
                  onKeyup: (input) =>
                    # do suggest request and show suggestions
                    searchstring = input.getValueForInput()
                    @__updateSuggestionsMenu(cdata, 0, searchstring, input, suggest_Menu_directInput, searchsuggest_xhr, layout, opts)
      inputX.render()

      # init suggestmenu
      suggest_Menu_directInput = new CUI.Menu
          element : inputX
          use_element_width_as_min_width: true

      # init xhr-object to abort running xhrs
      searchsuggest_xhr = { "xhr" : undefined }

      layout.replace(inputX, 'center')
      layout.removeClass('ez5-linked-object-edit')
      options =
        class: ''
      layout.__initPane(options, 'center')

    # did data change?
    that.__setEditorFieldStatus(cdata, layout)






  #######################################################################
  # zeige die gewählten Optionen im Datenmodell unter dem Button an
  getCustomDataOptionsInDatamodelInfo: (custom_settings) ->
    tags = []

    tags


CustomDataType.register(CustomDataTypeTNADiscovery)
