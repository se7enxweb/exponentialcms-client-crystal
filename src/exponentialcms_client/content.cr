module ExponentialCMS
  module Models
    class Content
      # Reads the field *name* as a *type*; see `ExponentialCMS.field_as`.
      #
      # ```
      # image = content.field_as(ExponentialCMS::Models::Image, "image")
      # related = content.field_as(Array(ExponentialCMS::Models::ContentReference), "related")
      # ```
      def field_as(type : T.class, name : String) : T? forall T
        ExponentialCMS.field_as(type, self, name)
      end
    end

    class ContentBase
      # Reads the field *name* as a *type*; see `ExponentialCMS.field_as`.
      #
      # ```
      # image = content.field_as(ExponentialCMS::Models::Image, "image")
      # related = content.field_as(Array(ExponentialCMS::Models::ContentReference), "related")
      # ```
      def field_as(type : T.class, name : String) : T? forall T
        ExponentialCMS.field_as(type, self, name)
      end
    end
  end
end
